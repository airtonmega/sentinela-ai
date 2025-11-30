# Infraestrutura - Sentinela AI

## 1. Configuração do Supabase

### 1.1 Criar Projeto Supabase
1. Acesse [supabase.com](https://supabase.com)
2. Crie novo projeto: `sentinela-ai-prod`
3. Escolha região: `South America (São Paulo)` para menor latência
4. Anote as credenciais:
   - `SUPABASE_URL`: `https://xxxxx.supabase.co`
   - `SUPABASE_KEY`: `eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...`

### 1.2 Criar Tabela `alerts`
Execute no SQL Editor do Supabase:

```sql
-- Tabela de Alertas
CREATE TABLE alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    camera_id VARCHAR(100) NOT NULL,
    timestamp TIMESTAMPTZ NOT NULL,
    initial_confidence DECIMAL(5,2) NOT NULL,
    is_verified_threat BOOLEAN DEFAULT false,
    ai_description TEXT,
    status VARCHAR(20) DEFAULT 'pending',
    metadata JSONB,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Índices para performance
CREATE INDEX idx_alerts_camera_id ON alerts(camera_id);
CREATE INDEX idx_alerts_timestamp ON alerts(timestamp DESC);
CREATE INDEX idx_alerts_status ON alerts(status);

-- RLS (Row Level Security) - Para acesso via Mobile App
ALTER TABLE alerts ENABLE ROW LEVEL SECURITY;

-- Política: Usuários autenticados podem ler todos os alertas
CREATE POLICY "Authenticated users can read alerts"
ON alerts FOR SELECT
TO authenticated
USING (true);

-- Política: Backend pode inserir alertas (usando service_role key)
CREATE POLICY "Service role can insert alerts"
ON alerts FOR INSERT
TO service_role
WITH CHECK (true);
```

### 1.3 Configurar Storage Bucket
1. No painel Supabase, vá em **Storage**
2. Criar bucket: `alert-clips`
3. Configurar como **Public** (ou Private com signed URLs)
4. Policy:

```sql
-- Permitir upload pelo backend (service_role)
CREATE POLICY "Backend can upload clips"
ON storage.objects FOR INSERT
TO service_role
WITH CHECK (bucket_id = 'alert-clips');

-- Permitir leitura por usuários autenticados
CREATE POLICY "Authenticated users can read clips"
ON storage.objects FOR SELECT
TO authenticated
USING (bucket_id = 'alert-clips');
```

---

## 2. Configuração do Google Cloud Platform

### 2.1 Criar Projeto GCP
```bash
# Instalar gcloud CLI
# https://cloud.google.com/sdk/docs/install

# Login
gcloud auth login

# Criar projeto
gcloud projects create sentinela-ai-prod --name="Sentinela AI"

# Definir projeto ativo
gcloud config set project sentinela-ai-prod

# Habilitar APIs necessárias
gcloud services enable \
  run.googleapis.com \
  aiplatform.googleapis.com \
  artifactregistry.googleapis.com \
  cloudbuild.googleapis.com
```

### 2.2 Configurar Artifact Registry
```bash
# Criar repositório Docker
gcloud artifacts repositories create sentinela-docker \
  --repository-format=docker \
  --location=southamerica-east1 \
  --description="Docker images for Sentinela AI"

# Autenticar Docker
gcloud auth configure-docker southamerica-east1-docker.pkg.dev
```

### 2.3 Deploy do Backend (Cloud Run)
```bash
cd backend-api

# Build e push da imagem
docker build -t southamerica-east1-docker.pkg.dev/sentinela-ai-prod/sentinela-docker/backend:latest .
docker push southamerica-east1-docker.pkg.dev/sentinela-ai-prod/sentinela-docker/backend:latest

# Deploy no Cloud Run
gcloud run deploy sentinela-backend \
  --image southamerica-east1-docker.pkg.dev/sentinela-ai-prod/sentinela-docker/backend:latest \
  --region southamerica-east1 \
  --platform managed \
  --allow-unauthenticated \
  --set-env-vars SUPABASE_URL=https://xxxxx.supabase.co,SUPABASE_KEY=eyJhbG...,GCP_PROJECT_ID=sentinela-ai-prod,GCP_LOCATION=us-central1 \
  --memory 512Mi \
  --cpu 1 \
  --max-instances 10
```

### 2.4 Configurar Vertex AI
```bash
# Habilitar Vertex AI API (já feito no passo 2.1)

# Criar service account para o backend
gcloud iam service-accounts create sentinela-backend-sa \
  --display-name="Sentinela Backend Service Account"

# Dar permissões para usar Vertex AI
gcloud projects add-iam-policy-binding sentinela-ai-prod \
  --member="serviceAccount:sentinela-backend-sa@sentinela-ai-prod.iam.gserviceaccount.com" \
  --role="roles/aiplatform.user"

# Anexar ao Cloud Run (redeploy)
gcloud run services update sentinela-backend \
  --service-account sentinela-backend-sa@sentinela-ai-prod.iam.gserviceaccount.com \
  --region southamerica-east1
```

---

## 3. Configuração do Edge (Hardware Local)

### 3.1 Instalar Docker no Intel N100
```bash
# Ubuntu Server 22.04
sudo apt update
sudo apt install -y docker.io docker-compose
sudo usermod -aG docker $USER
```

### 3.2 Instalar Zigbee2MQTT
```yaml
# docker-compose.yml
version: '3.8'
services:
  mqtt:
    image: eclipse-mosquitto:2.0
    container_name: mosquitto
    ports:
      - "1883:1883"
    volumes:
      - ./mosquitto.conf:/mosquitto/config/mosquitto.conf
    restart: unless-stopped

  zigbee2mqtt:
    image: koenkk/zigbee2mqtt:latest
    container_name: zigbee2mqtt
    depends_on:
      - mqtt
    volumes:
      - ./zigbee2mqtt-data:/app/data
    devices:
      - /dev/ttyUSB0:/dev/ttyUSB0  # Adaptador Zigbee
    environment:
      - TZ=America/Sao_Paulo
    restart: unless-stopped
```

**mosquitto.conf:**
```conf
listener 1883
allow_anonymous true
```

### 3.3 Executar Edge Node
```bash
# Clonar projeto
git clone https://github.com/your-repo/sentinela-ai.git
cd sentinela-ai/edge-node

# Configurar .env
cp .env.example .env
nano .env  # Editar com valores reais

# Baixar modelo YOLOv8 (OpenVINO)
# (Seguir instruções do README.md)

# Executar container
docker-compose up -d sentinela-edge
```

---

## 4. Variáveis de Ambiente

### Backend (.env)
```env
SUPABASE_URL=https://xxxxx.supabase.co
SUPABASE_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
GCP_PROJECT_ID=sentinela-ai-prod
GCP_LOCATION=us-central1
PORT=8080
```

### Edge Node (.env)
```env
CAMERA_RTSP_URL=rtsp://admin:senha123@192.168.1.100:554/stream1
CAMERA_ID=camera_entrada_principal
BACKEND_API_URL=https://sentinela-backend-xxxxxxxxx-uc.a.run.app
MODEL_PATH=./models/yolov8n.xml
CONFIDENCE_THRESHOLD=0.6
MQTT_BROKER=localhost
MQTT_PORT=1883
MQTT_TOPIC_SIREN=zigbee2mqtt/sirene_tuya/set
```

---

## 5. Próximos Passos
1. ✅ Criar projeto Supabase
2. ✅ Executar SQL para criar tabela `alerts`
3. ✅ Criar projeto GCP e habilitar APIs
4. 🔄 Deploy do Backend no Cloud Run
5. 🔄 Configurar Edge Node (hardware)
6. 🔄 Criar Flutter App
