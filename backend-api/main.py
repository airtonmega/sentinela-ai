import os
from fastapi import FastAPI, HTTPException, BackgroundTasks, Request, Depends
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from dotenv import load_dotenv
from supabase import create_client, Client
import vertexai
from vertexai.generative_models import GenerativeModel, Part
import base64
import json
from typing import Optional, Dict, Any
from datetime import datetime
import paho.mqtt.publish as publish

# Firebase Admin SDK for FCM
try:
    import firebase_admin
    from firebase_admin import credentials, messaging
    FIREBASE_AVAILABLE = True
except ImportError:
    FIREBASE_AVAILABLE = False
    print("WARNING: Firebase Admin SDK not installed. Push notifications disabled.")

# Load environment variables
load_dotenv()

# Configuration
SUPABASE_URL = os.getenv("SUPABASE_URL")
SUPABASE_KEY = os.getenv("SUPABASE_KEY")
GCP_PROJECT_ID = os.getenv("GCP_PROJECT_ID")
GCP_LOCATION = os.getenv("GCP_LOCATION", "us-central1")
MQTT_BROKER = os.getenv("MQTT_BROKER", "localhost")
MQTT_PORT = int(os.getenv("MQTT_PORT", "1883"))

app = FastAPI(title="Sentinela AI Backend")

# CORS
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Initialize Supabase Client
supabase: Client = None
if SUPABASE_URL and SUPABASE_KEY:
    supabase = create_client(SUPABASE_URL, SUPABASE_KEY)
else:
    print("WARNING: Supabase credentials not found. DB operations will fail.")

# Vertex AI will be initialized lazily (on first use)
VERTEX_AI_INITIALIZED = False

def init_vertex_ai():
    """Lazy initialization of Vertex AI."""
    global VERTEX_AI_INITIALIZED
    if not VERTEX_AI_INITIALIZED and GCP_PROJECT_ID:
        try:
            vertexai.init(project=GCP_PROJECT_ID, location=GCP_LOCATION)
            VERTEX_AI_INITIALIZED = True
            print("Vertex AI initialized successfully")
        except Exception as e:
            print(f"WARNING: Vertex AI initialization failed: {e}")
    return VERTEX_AI_INITIALIZED

# Initialize Firebase Admin (if available)
if FIREBASE_AVAILABLE and os.path.exists("firebase-sa-key.json"):
    try:
        cred = credentials.Certificate("firebase-sa-key.json")
        firebase_admin.initialize_app(cred)
        print("Firebase Admin SDK initialized")
    except Exception as e:
        print(f"Firebase initialization failed: {e}")
        FIREBASE_AVAILABLE = False

# Models
class AlertPayload(BaseModel):
    camera_id: str
    timestamp: str
    confidence: float
    image_base64: Optional[str] = None
    image_url: Optional[str] = None
    metadata: Optional[Dict[str, Any]] = {}

class PanicRequest(BaseModel):
    camera_id: str
    user_id: Optional[str] = None
    timestamp: Optional[str] = None

class DeviceRegistration(BaseModel):
    fcm_token: str
    platform: str
    user_id: str

class AlertStatusUpdate(BaseModel):
    status: str  # dismissed, archived, verified

# Helper: Verify Threat with Gemini
async def verify_threat_with_gemini(image_data: str, is_url: bool = False) -> Dict[str, Any]:
    """Sends image to Gemini 1.5 Flash to verify if it's a real threat."""
    if not GCP_PROJECT_ID:
        return {"is_threat": False, "description": "Vertex AI not configured."}
    
    # Lazy init Vertex AI
    if not init_vertex_ai():
        return {"is_threat": False, "description": "Vertex AI initialization failed."}

    try:
        model = GenerativeModel("gemini-1.5-flash-001")
        
        prompt = """
        Analyze this security camera frame. 
        Return JSON with boolean 'is_threat' (true if weapon, mask, climbing fence, aggressive behavior; false if delivery, resident walking, pet) 
        and a short 'description'.
        JSON format: {"is_threat": boolean, "description": "string"}
        """

        if is_url:
            return {"is_threat": False, "description": "Image URL processing not implemented yet."}
        
        image_part = Part.from_data(
            mime_type="image/jpeg",
            data=base64.b64decode(image_data)
        )

        generation_config = {
            "max_output_tokens": 2048,
            "temperature": 0.4,
            "top_p": 1,
            "top_k": 32,
            "response_mime_type": "application/json",
        }

        responses = model.generate_content(
            [prompt, image_part],
            generation_config=generation_config,
            stream=False,
        )
        
        response_text = responses.text
        response_text = response_text.replace("```json", "").replace("```", "").strip()
        
        result = json.loads(response_text)
        return result

    except Exception as e:
        print(f"Error calling Vertex AI: {e}")
        return {"is_threat": False, "description": f"AI Verification Failed: {str(e)}"}

# Helper: Send Push Notification
async def send_push_notification(user_id: str, alert: Dict):
    """Send FCM push notification to user's devices."""
    if not FIREBASE_AVAILABLE or not supabase:
        print("Push notifications not available")
        return
    
    try:
        # Get user's FCM tokens
        devices = supabase.table("user_devices")\
            .select("fcm_token")\
            .eq("user_id", user_id)\
            .execute()
        
        tokens = [d['fcm_token'] for d in devices.data if d.get('fcm_token')]
        
        if not tokens:
            print(f"No FCM tokens found for user {user_id}")
            return
        
        # Create notification
        message = messaging.MulticastMessage(
            notification=messaging.Notification(
                title="🚨 Alerta de Segurança",
                body=alert.get('ai_description', 'Nova detecção registrada'),
            ),
            data={
                'alert_id': str(alert['id']),
                'camera_id': alert['camera_id'],
                'is_threat': str(alert.get('is_verified_threat', False)),
            },
            tokens=tokens,
        )
        
        # Send
        response = messaging.send_multicast(message)
        print(f"Successfully sent {response.success_count} notifications")
        
    except Exception as e:
        print(f"Error sending push notification: {e}")

# Background Task: Process Alert
async def process_alert(payload: AlertPayload):
    print(f"Processing alert for camera {payload.camera_id}")
    
    # 1. Verify with AI
    verification_result = {"is_threat": False, "description": "No image provided"}
    
    if payload.image_base64:
        verification_result = await verify_threat_with_gemini(payload.image_base64)
    
    print(f"Verification Result: {verification_result}")

    # 2. Update Supabase
    if supabase:
        try:
            data = {
                "camera_id": payload.camera_id,
                "timestamp": payload.timestamp,
                "initial_confidence": payload.confidence,
                "is_verified_threat": verification_result.get("is_threat", False),
                "ai_description": verification_result.get("description", ""),
                "status": "verified" if verification_result.get("is_threat") else "dismissed",
                "metadata": payload.metadata,
                "created_at": datetime.utcnow().isoformat()
            }
            
            response = supabase.table("alerts").insert(data).execute()
            print("Alert saved to Supabase:", response.data)
            
            alert_id = response.data[0]['id'] if response.data else None
            
            # 3. Send Push Notification if threat
            if verification_result.get("is_threat") and alert_id:
                print("Sending push notification...")
                # Get camera owner
                camera = supabase.table("cameras")\
                    .select("owner_id")\
                    .eq("id", payload.camera_id)\
                    .single()\
                    .execute()
                
                if camera.data:
                    await send_push_notification(
                        camera.data['owner_id'],
                        {**data, 'id': alert_id}
                    )
                
        except Exception as e:
            print(f"Error saving to Supabase: {e}")

@app.post("/webhook/edge-alert")
async def receive_edge_alert(payload: AlertPayload, background_tasks: BackgroundTasks):
    """Endpoint called by Edge Node when a person is detected."""
    background_tasks.add_task(process_alert, payload)
    return {"status": "received", "message": "Alert queued for verification"}

@app.post("/panic")
async def trigger_panic(request: PanicRequest):
    """Emergency panic button - triggers siren via MQTT."""
    try:
        # Publish MQTT message to trigger siren
        mqtt_topic = f"zigbee2mqtt/siren_{request.camera_id}/set"
        payload = json.dumps({"state": "ON", "duration": 10})
        
        publish.single(
            mqtt_topic,
            payload,
            hostname=MQTT_BROKER,
            port=MQTT_PORT,
            qos=1
        )
        
        # Log panic event in Supabase
        if supabase and request.user_id:
            supabase.table("panic_events").insert({
                "camera_id": request.camera_id,
                "user_id": request.user_id,
                "timestamp": request.timestamp or datetime.utcnow().isoformat(),
            }).execute()
        
        return {"status": "success", "message": "Siren triggered"}
    except Exception as e:
        print(f"Error triggering panic: {e}")
        raise HTTPException(status_code=500, detail=str(e))

@app.post("/devices/register")
async def register_device(device: DeviceRegistration):
    """Register FCM device token for push notifications."""
    if not supabase:
        raise HTTPException(status_code=503, detail="Database not available")
    
    try:
        supabase.table("user_devices").upsert({
            "user_id": device.user_id,
            "fcm_token": device.fcm_token,
            "platform": device.platform,
            "updated_at": datetime.utcnow().isoformat(),
        }).execute()
        
        return {"status": "success", "message": "Device registered"}
    except Exception as e:
        print(f"Error registering device: {e}")
        raise HTTPException(status_code=500, detail=str(e))

@app.patch("/alerts/{alert_id}")
async def update_alert(alert_id: str, update: AlertStatusUpdate):
    """Update alert status (dismissed, archived, verified)."""
    if not supabase:
        raise HTTPException(status_code=503, detail="Database not available")
    
    try:
        supabase.table("alerts").update({
            "status": update.status,
            "updated_at": datetime.utcnow().isoformat(),
        }).eq("id", alert_id).execute()
        
        return {"status": "success", "message": "Alert updated"}
    except Exception as e:
        print(f"Error updating alert: {e}")
        raise HTTPException(status_code=500, detail=str(e))

@app.get("/cameras")
async def list_cameras(user_id: str):
    """List user's cameras."""
    if not supabase:
        raise HTTPException(status_code=503, detail="Database not available")
    
    try:
        cameras = supabase.table("cameras")\
            .select("*")\
            .eq("owner_id", user_id)\
            .execute()
        
        return {"cameras": cameras.data}
    except Exception as e:
        print(f"Error fetching cameras: {e}")
        raise HTTPException(status_code=500, detail=str(e))

@app.get("/")
def health_check():
    return {
        "status": "ok",
        "service": "Sentinela AI Backend",
        "timestamp": datetime.utcnow().isoformat(),
        "features": {
            "vertex_ai": GCP_PROJECT_ID is not None,
            "supabase": supabase is not None,
            "firebase_fcm": FIREBASE_AVAILABLE,
        }
    }
