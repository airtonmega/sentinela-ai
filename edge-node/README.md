# Edge Node - Sentinela AI

## Descrição
Serviço Edge que roda localmente em mini-PCs Intel N100 (Linux). Responsável por:
- Capturar stream RTSP de câmeras IP (Intelbras)
- Detectar pessoas usando YOLOv8 otimizado com OpenVINO
- Enviar alertas ao Backend na nuvem (Google Cloud Run)
- Controlar dispositivos IoT via MQTT (sirenes Tuya)

## Requisitos de Hardware
- **CPU:** Intel N100 (x86_64) com suporte a OpenVINO
- **RAM:** 4GB mínimo
- **SO:** Ubuntu Server 22.04 ou similar
- **Câmera:** IP com suporte RTSP (testado com Intelbras)

## Instalação Local (Dev)

### 1. Converter Modelo YOLOv8 para OpenVINO
```bash
# Instalar ultralytics
pip install ultralytics openvino-dev

# Exportar YOLOv8n para OpenVINO
yolo export model=yolov8n.pt format=openvino
# Isso gera: yolov8n_openvino_model/yolov8n.xml

# Mover modelo para pasta do projeto
mkdir -p models
cp yolov8n_openvino_model/yolov8n.xml models/
cp yolov8n_openvino_model/yolov8n.bin models/
```

### 2. Configurar Variáveis de Ambiente
```bash
cp .env.example .env
# Editar .env com suas credenciais
```

### 3. Instalar Dependências
```bash
python3 -m venv venv
source venv/bin/activate
pip install -r requirements.txt
```

### 4. Executar
```bash
python main.py
```

## Deploy com Docker

### Build
```bash
docker build -t sentinela-edge-node .
```

### Run
```bash
docker run -d \
  --name sentinela-edge \
  --env-file .env \
  -v $(pwd)/models:/app/models \
  sentinela-edge-node
```

## Notas
- O modelo OpenVINO `.xml` e `.bin` devem estar na pasta `models/`
- Para testar sem câmera real, pode usar um arquivo de vídeo: `CAMERA_RTSP_URL=video.mp4`
- MQTT está mockado; para produção, conecte a um broker real (Mosquitto, HiveMQ)
