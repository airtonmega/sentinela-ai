# Sentinela AI - Guia de Início Rápido

## 🚀 Setup Rápido (15 minutos)

### Passo 1: Verificar Pré-requisitos ✅

```bash
cd sentinela-ai
./scripts/check-prerequisites.sh
```

**Requisitos mínimos:**
- ✅ Google Cloud SDK (`gcloud`)
- ✅ Docker Desktop
- ✅ Git

### Passo 2: Configurar GCP 🔧

```bash
# Este script irá:
# - Autenticar no GCP
# - Criar projeto
# - Habilitar APIs
# - Criar service account
# - Gerar credenciais

./scripts/setup-gcp-project.sh
```

**Você precisará:**
- Conta Google
- Billing Account ID (pode ser obtido em console ou via script)

**Outputs:**
- `gcp-config.env` - Configurações do projeto
- `sa-key-sentinela-ai-prod-XXXXX.json` - Chave para CI/CD

### Passo 3: Configurar Supabase 🗄️

**Opção A: Manual (recomendado primeira vez)**

1. Acessar https://supabase.com
2. Criar novo projeto: "sentinela-ai-prod"
3. Escolher região: South America (São Paulo)
4. Copiar:
   - Project URL
   - `anon` public key
   - `service_role` secret key

5. Executar SQL no SQL Editor:

```bash
cat infra/supabase-schema.sql
# Copiar e colar no Supabase SQL Editor > Execute
```

6. Criar Storage Bucket:
   - Nome: `alert-clips`
   - Public: ✅ Yes

**Opção B: Script automatizado**

```bash
./scripts/setup-supabase.sh
# Seguir instruções interativas
```

### Passo 4: Deploy Backend no GCP ☁️

```bash
# Carregar configurações
source gcp-config.env

# Deploy automatizado
./scripts/deploy-backend.sh
```

**O que acontece:**
- ✅ Build Docker image
- ✅ Push para Artifact Registry
- ✅ Deploy no Cloud Run
- ✅ Configurar secrets
- ✅ Health check

**Resultado:**
```
Service URL: https://sentinela-backend-xxxx-uc.a.run.app
```

### Passo 5: Build Mobile App 📱

```bash
cd mobile-app

# Instalar dependências
flutter pub get

# Android APK
flutter build apk --release \
  --dart-define=ENV=production \
  --dart-define=SUPABASE_URL="https://xxx.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="eyJhbG..." \
  --dart-define=BACKEND_URL="https://sentinela-backend-xxx.run.app"

# APK estará em: build/app/outputs/flutter-apk/app-release.apk
```

### Passo 6: Edge Node (Esta Máquina) 🖥️

Como você está usando **esta máquina Windows com WSL/Linux isolado**:

```bash
# No WSL/Linux
cd sentinela-ai/edge-node

# Configurar .env
cp .env.example .env
nano .env

# Editar:
# CAMERA_RTSP_URL=rtsp://admin:senha@IP-DA-CAMERA:554/stream1
# BACKEND_API_URL=https://sentinela-backend-xxx.run.app
# MQTT_BROKER=localhost

# Baixar modelo YOLOv8 e converter para OpenVINO
pip install ultralytics openvino-dev
yolo export model=yolov8n.pt format=openvino

# Mover modelo
mkdir -p models
mv yolov8n_openvino_model/* models/

# Executar stack (MQTT + Zigbee2MQTT + Edge Node)
cd ../infra
docker-compose up -d

# Verificar logs
docker logs -f sentinela_edge_node
```

---

## 📊 Verificação Completa

### 1. Backend Health Check

```bash
curl https://sentinela-backend-xxx.run.app/
# {"status":"ok","service":"Sentinela AI Backend"}
```

### 2. Testar Webhook

```bash
curl -X POST https://sentinela-backend-xxx.run.app/webhook/edge-alert \
  -H "Content-Type: application/json" \
  -d '{
    "camera_id": "camera_test",
    "timestamp": "2024-01-01T10:00:00Z",
    "confidence": 0.85,
    "image_base64": "dGVzdA==",
    "metadata": {}
  }'
```

### 3. Verificar Supabase

```sql
-- No Supabase SQL Editor
SELECT * FROM alerts ORDER BY created_at DESC LIMIT 10;
```

### 4. Mobile App

- Instalar APK no dispositivo Android
- Fazer login (criar usuário no Supabase Authentication)
- Verificar feed de alertas

### 5. Edge Node

```bash
# Ver detecções em tempo real
docker logs -f sentinela_edge_node | grep DETECÇÃO

# Testar MQTT
docker exec -it sentinela_mqtt mosquitto_sub -t '#' -v
```

---

## 🛠️ Troubleshooting Rápido

### Backend não responde
```bash
gcloud run services describe sentinela-backend --region=southamerica-east1
gcloud run logs read sentinela-backend --region=southamerica-east1 --limit=50
```

### Edge Node não detecta
```bash
# Verificar modelo
ls -la edge-node/models/yolov8n.xml

# Testar RTSP
ffplay rtsp://admin:senha@IP:554/stream1
```

### App não recebe alertas
- Verificar RLS policies no Supabase
- Testar inserção manual no SQL Editor
- Verificar network no App (dev tools)

---

## 📞 Próximos Passos

1. **CI/CD:** Configurar GitHub Actions (secrets já documentados)
2. **Monitoring:** Dashboard Cloud Monitoring (Terraform já configurado)
3. **FCM:** Adicionar Firebase para push notifications
4. **Produção:** Teste end-to-end completo

**Tempo estimado total:** ~45 minutos
