# Edge Node - Health Check HTTP Server
# Starts a simple HTTP server on port 8000 for health checks

from http.server import HTTPServer, BaseHTTPRequestHandler
import json
import threading
import time

health_status = {
    "status": "healthy",
    "last_frame_time": None,
    "mqtt_connected": False,
    "detection_count": 0,
}

class HealthCheckHandler(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        # Suppress default logging
        pass
    
    def do_GET(self):
        if self.path == '/health':
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            
            response = {
                **health_status,
                "uptime_seconds": int(time.time() - start_time),
            }
            self.wfile.write(json.dumps(response).encode())
        elif self.path == '/metrics':
            # Prometheus-style metrics
            self.send_response(200)
            self.send_header('Content-Type', 'text/plain')
            self.end_headers()
            
            metrics = f"""# HELP sentinela_detections_total Total number of detections
# TYPE sentinela_detections_total counter
sentinela_detections_total {health_status['detection_count']}

# HELP sentinela_mqtt_connected MQTT connection status
# TYPE sentinela_mqtt_connected gauge
sentinela_mqtt_connected {1 if health_status['mqtt_connected'] else 0}

# HELP sentinela_uptime_seconds Uptime in seconds
# TYPE sentinela_uptime_seconds counter
sentinela_uptime_seconds {int(time.time() - start_time)}
"""
            self.wfile.write(metrics.encode())
        else:
            self.send_response(404)
            self.end_headers()

def start_health_server(port=8000):
    """Start health check server in background thread."""
    global start_time
    start_time = time.time()
    
    server = HTTPServer(('0.0.0.0', port), HealthCheckHandler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    print(f"[HEALTH] ✓ Health check server running on port {port}")
    print(f"[HEALTH]   - http://localhost:{port}/health")
    print(f"[HEALTH]   - http://localhost:{port}/metrics")

if __name__ == "__main__":
    start_health_server()
    
    # Keep alive
    try:
        while True:
            time.sleep(1)
    except KeyboardInterrupt:
        print("\nShutdown")
