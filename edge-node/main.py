import os
import cv2
import time
import base64
import json
from datetime import datetime
from pathlib import Path
from typing import Optional
import requests
from dotenv import load_dotenv
import paho.mqtt.client as mqtt
from detector import YOLOv8OpenVINODetector, FrameBuffer
from health_server import start_health_server, health_status

# Carregar variáveis de ambiente
load_dotenv()

# Configurações
CAMERA_RTSP_URL = os.getenv("CAMERA_RTSP_URL", "rtsp://admin:password@192.168.1.100:554/stream1")
BACKEND_API_URL = os.getenv("BACKEND_API_URL", "http://localhost:8080")
CAMERA_ID = os.getenv("CAMERA_ID", "camera_01")
MODEL_PATH = os.getenv("MODEL_PATH", "./models/yolov8n.xml")
CONFIDENCE_THRESHOLD = float(os.getenv("CONFIDENCE_THRESHOLD", "0.6"))
HEALTH_CHECK_PORT = int(os.getenv("HEALTH_CHECK_PORT", "8000"))

# MQTT (Mock para agora)
MQTT_BROKER = os.getenv("MQTT_BROKER", "localhost")
MQTT_PORT = int(os.getenv("MQTT_PORT", "1883"))
MQTT_TOPIC_SIREN = os.getenv("MQTT_TOPIC_SIREN", "zigbee2mqtt/siren/set")

# Variáveis globais
detection_cooldown = 10  # segundos entre alertas consecutivos
last_alert_time = 0


class EdgeNode:
    """
    Nó Edge para detecção de pessoas e envio de alertas.
    """
    def __init__(self):
        self.detector = YOLOv8OpenVINODetector(MODEL_PATH, CONFIDENCE_THRESHOLD)
        self.frame_buffer = FrameBuffer(fps=15, duration_seconds=5)
        self.mqtt_client = None
        self.setup_mqtt()
        
        # Start health check server
        start_health_server(HEALTH_CHECK_PORT)
        
        # Update health status
        health_status['mqtt_connected'] = self.mqtt_client and self.mqtt_client.is_connected()
        
    def setup_mqtt(self):
        """
        Configura conexão MQTT real com broker (Mosquitto/zigbee2mqtt).
        Inclui auto-reconnect e error handling.
        """
        try:
            self.mqtt_client = mqtt.Client(client_id="sentinela_edge_node")
            
            # Configurar reconnect automático
            self.mqtt_client.reconnect_delay_set(min_delay=1, max_delay=120)
            
            # Callbacks
            def on_connect(client, userdata, flags, rc):
                if rc == 0:
                    print(f"[MQTT] ✓ Conectado com sucesso ao broker {MQTT_BROKER}:{MQTT_PORT}")
                    # Subscribe to topics if needed
                    # client.subscribe("zigbee2mqtt/#")
                else:
                    print(f"[MQTT] ✗ Falha na conexão. Código: {rc}")
            
            def on_disconnect(client, userdata, rc):
                if rc != 0:
                    print(f"[MQTT] ⚠ Desconectado inesperadamente (rc={rc}). Tentando reconectar...")
                else:
                    print("[MQTT] Desconectado normalmente")
            
            def on_log(client, userdata, level, buf):
                # Uncomment for debug
                # print(f"[MQTT] {buf}")
                pass
            
            self.mqtt_client.on_connect = on_connect
            self.mqtt_client.on_disconnect = on_disconnect
            self.mqtt_client.on_log = on_log
            
            # Conectar ao broker
            print(f"[MQTT] Iniciando conexão com {MQTT_BROKER}:{MQTT_PORT}...")
            self.mqtt_client.connect(MQTT_BROKER, MQTT_PORT, 60)
            self.mqtt_client.loop_start()  # Thread não-bloqueante
            
        except Exception as e:
            print(f"[MQTT] ✗ Erro ao configurar: {e}")
            self.mqtt_client = None
    
    def trigger_siren(self):
        """
        Envia comando MQTT para disparar sirene Tuya via zigbee2mqtt.
        """
        if self.mqtt_client and self.mqtt_client.is_connected():
            payload = json.dumps({"state": "ON", "duration": 5})
            result = self.mqtt_client.publish(MQTT_TOPIC_SIREN, payload, qos=1)
            
            if result.rc == mqtt.MQTT_ERR_SUCCESS:
                print(f"[MQTT] ✓ Sirene acionada via {MQTT_TOPIC_SIREN}")
            else:
                print(f"[MQTT] ✗ Falha ao publicar. Código: {result.rc}")
        else:
            print("[MQTT] ✗ Cliente MQTT não conectado. Não foi possível acionar sirene.")
    
    def save_clip(self, frames: list, output_path: str):
        """
        Salva lista de frames como vídeo MP4.
        """
        if not frames:
            return
        
        height, width = frames[0].shape[:2]
        fourcc = cv2.VideoWriter_fourcc(*'mp4v')
        out = cv2.VideoWriter(output_path, fourcc, 15.0, (width, height))
        
        for frame in frames:
            out.write(frame)
        
        out.release()
        print(f"[CLIP] Salvo em {output_path}")
    
    def send_alert(self, frame: np.ndarray, confidence: float):
        """
        Envia alerta para o Backend API.
        """
        global last_alert_time
        
        # Encode frame como JPEG
        _, buffer = cv2.imencode('.jpg', frame)
        image_base64 = base64.b64encode(buffer).decode('utf-8')
        
        # Payload
        payload = {
            "camera_id": CAMERA_ID,
            "timestamp": datetime.utcnow().isoformat() + "Z",
            "confidence": confidence,
            "image_base64": image_base64,
            "metadata": {
                "location": "Entrada Principal",
                "device": "Intel N100 Mini PC"
            }
        }
        
        try:
            response = requests.post(
                f"{BACKEND_API_URL}/webhook/edge-alert",
                json=payload,
                timeout=5
            )
            if response.status_code == 200:
                print(f"[ALERT] Enviado com sucesso: {response.json()}")
                last_alert_time = time.time()
            else:
                print(f"[ALERT] Erro HTTP {response.status_code}: {response.text}")
        except Exception as e:
            print(f"[ALERT] Erro ao enviar: {e}")
    
    def process_stream(self):
        """
        Loop principal: lê stream RTSP e processa frames.
        """
        global last_alert_time
        
        # Conectar à câmera
        cap = cv2.VideoCapture(CAMERA_RTSP_URL)
        if not cap.isOpened():
            print(f"[ERRO] Não foi possível abrir stream: {CAMERA_RTSP_URL}")
            return
        
        print(f"[STREAM] Conectado a {CAMERA_RTSP_URL}")
        
        frame_count = 0
        
        while True:
            ret, frame = cap.read()
            if not ret:
                print("[STREAM] Fim do stream ou erro de leitura")
                break
            
            frame_count += 1
            
            # Adicionar ao buffer
            self.frame_buffer.add(frame)
            
            # Processar a cada 2 frames (otimização)
            if frame_count % 2 != 0:
                continue
            
            # Detectar pessoas
            detections = self.detector.detect(frame)
            
            if detections:
                # Verificar cooldown
                current_time = time.time()
                if current_time - last_alert_time < detection_cooldown:
                    print(f"[COOLDOWN] Aguardando {detection_cooldown - (current_time - last_alert_time):.1f}s")
                    continue
                
                # Pegar detecção com maior confiança
                best_detection = max(detections, key=lambda d: d["confidence"])
                
                print(f"[DETECÇÃO] Pessoa detectada! Confiança: {best_detection['confidence']:.2f}")
                
                # Salvar clip (opcional - pode ser enviado para Supabase Storage depois)
                # buffered_frames = self.frame_buffer.get_all()
                # self.save_clip(buffered_frames, f"./clips/alert_{int(time.time())}.mp4")
                
                # Enviar alerta
                self.send_alert(frame, best_detection["confidence"])
        
        cap.release()
        print("[STREAM] Encerrado")


if __name__ == "__main__":
    import signal
    import sys
    
    print("=== Sentinela AI - Edge Node ===")
    print(f"Câmera: {CAMERA_ID}")
    print(f"Backend: {BACKEND_API_URL}")
    print(f"Modelo: {MODEL_PATH}")
    print("=" * 40)
    
    node = EdgeNode()
    
    # Graceful shutdown handler
    def signal_handler(sig, frame):
        print("\n[INFO] 🛑 Recebido sinal de shutdown. Encerrando gracefully...")
        
        # Cleanup MQTT
        if node.mqtt_client and node.mqtt_client.is_connected():
            node.mqtt_client.loop_stop()
            node.mqtt_client.disconnect()
            print("[MQTT] ✓ Desconectado")
        
        # Cleanup other resources if needed
        print("[INFO] ✓ Shutdown completo")
        sys.exit(0)
    
    # Register signal handlers
    signal.signal(signal.SIGINT, signal_handler)   # Ctrl+C
    signal.signal(signal.SIGTERM, signal_handler)  # Docker stop
    
    try:
        node.process_stream()
    except KeyboardInterrupt:
        signal_handler(None, None)
    except Exception as e:
        print(f"\n[ERROR] ❌ Erro fatal: {e}")
        signal_handler(None, None)
