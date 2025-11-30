# Sentinela AI - Production Deployment Guide

## 📋 Pré-requisitos

### Ferramentas Necessárias
- ✅ Google Cloud SDK (`gcloud`)
- ✅ Docker Desktop
- ✅ Terraform >= 1.0
- ✅ Flutter SDK >= 3.16
- ✅ Git
- ✅ Python 3.11+

### Contas Necessárias
- 🔑 Google Cloud Platform (com billing habilitado)
- 🔑 Supabase Account
- 🔑 Sentry Account (opcional, para error tracking)
- 🔑 Firebase Project (para push notifications)

---

## 🚀 Deployment Automatizado

### 1. Setup Inicial

```bash
# Clone o repositório
git clone <repository-url>
cd sentinela-ai

# Tornar scripts executáveis
chmod +x scripts/*.sh

# Instalar dependências locais (para testes)
python -m venv venv
source venv/bin/activate  # Linux/Mac
# ou
venv\Scripts\activate  # Windows

pip install -r backend-api/requirements.txt
```

### 2. Configurar Supabase

```bash
# Executar script de setup
./scripts/setup-supabase.sh

# Alternativamente, manual:
# 1. Criar projeto em https://supabase.com
# 2. Executar SQL: infra/supabase-schema.sql
# 3. Criar bucket: alert-clips
# 4. Copiar URL e Keys
```

### 3. Deploy com Terraform (Recomendado)

```bash
cd terraform

# Inicializar Terraform
terraform init

# Criar bucket para state (primeira vez)
gsutil mb -p <PROJECT_ID> -l southamerica-east1 gs://sentinela-terraform-state

# Planejar deployment
terraform plan \
  -var="project_id=sentinela-ai-prod" \
  -var="environment=prod"

# Aplicar infraestrutura
terraform apply \
  -var="project_id=sentinela-ai-prod" \
  -var="environment=prod"

# Salvar URL do backend
export BACKEND_URL=$(terraform output -raw backend_url)
echo "Backend URL: $BACKEND_URL"
```

### 4. Configurar Secrets

```bash
# Adicionar secrets no Secret Manager
echo -n "https://xxxxx.supabase.co" | \
  gcloud secrets versions add SUPABASE_URL --data-file=-

echo -n "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..." | \
  gcloud secrets versions add SUPABASE_KEY --data-file=-
```

### 5. Deploy Backend (Script Automatizado)

```bash
# Deploy completo com validações
./scripts/deploy-backend.sh

# Verificar logs
gcloud run logs read sentinela-backend \
  --region=southamerica-east1 \
  --limit=50
```

### 6. Build Mobile App

```bash
cd mobile-app

# Android
flutter build apk --release \
  --dart-define=ENV=production \
  --dart-define=SUPABASE_URL=https://xxxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJhbG... \
  --dart-define=BACKEND_URL=$BACKEND_URL \
  --dart-define=SENTRY_DSN=https://...

# iOS
flutter build ios --release \
  --dart-define=ENV=production \
  --dart-define=SUPABASE_URL=https://xxxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJhbG... \
  --dart-define=BACKEND_URL=$BACKEND_URL

# Outputs:
# - Android: mobile-app/build/app/outputs/flutter-apk/app-release.apk
# - iOS: mobile-app/build/ios/iphoneos/Runner.app
```

---

## 🔐 Segurança em Produção

### Backend Security Checklist

- [x] Usar HTTPS (Cloud Run force SSL)
- [x] Validar inputs com Pydantic models
- [x] Secrets no Secret Manager (não em env vars)
- [x] Service Account com permissões mínimas
- [x] Rate limiting (implementar com Cloud Armor)
- [ ] API Authentication (adicionar JWT validation)
- [x] Logging e monitoring habilitados

### Mobile Security Checklist

- [x] SSL Pinning (implementar em produção)
- [x] Obfuscação de código (`--obfuscate`)
- [x] ProGuard rules (Android)
- [x] Keystore protegido (Android)
- [x] App Transport Security (iOS)
- [x] Sentry para crash reporting

### Edge Security Checklist

- [ ] MQTT com autenticação (usuário/senha)
- [ ] TLS para MQTT (porta 8883)
- [ ] Firewall rules (apenas portas necessárias)
- [ ] VPN para acesso remoto ao Edge Node
- [ ] Docker rootless mode

---

## 📊 Monitoring & Observability

### Cloud Monitoring Dashboards

```bash
# Criar dashboard customizado
gcloud monitoring dashboards create --config-from-file=infra/monitoring-dashboard.json
```

### Alertas Configurados (via Terraform)

- ✅ High Error Rate (>5% 5xx errors)
- ✅ High Latency (>2s p99)
- ✅ Low Availability (<99%)
- ✅ High CPU Usage (>80%)

### Logs Centralizados

```bash
# Visualizar logs em tempo real
gcloud run logs tail sentinela-backend --region=southamerica-east1

# Buscar erros
gcloud run logs read sentinela-backend \
  --region=southamerica-east1 \
  --filter="severity>=ERROR" \
  --limit=100
```

---

## 🧪 Testes Automatizados

### Backend Tests

```bash
cd backend-api

# Unit tests
pytest tests/ -v --cov=. --cov-report=html

# Load testing (com Locust)
pip install locust
locust -f tests/load_test.py --host=$BACKEND_URL
```

### Mobile Tests

```bash
cd mobile-app

# Unit tests
flutter test

# Integration tests
flutter drive --target=test_driver/app.dart

# Widget tests
flutter test --coverage
genhtml coverage/lcov.info -o coverage/html
```

---

## 🔄 CI/CD Pipeline

### GitHub Actions (Configurado)

**Triggers:**
- Push to `main` → Deploy to Production
- Push to `develop` → Deploy to Staging
- Pull Request → Run tests only

**Secrets Necessários:**
```
GCP_PROJECT_ID
GCP_SA_KEY (Service Account JSON)
SUPABASE_URL
SUPABASE_ANON_KEY
SENTRY_DSN
```

### Manual Deployment

```bash
# Deploy específico de uma versão
gcloud run deploy sentinela-backend \
  --image=gcr.io/sentinela-ai-prod/backend:v1.2.3 \
  --region=southamerica-east1

# Rollback para revisão anterior
gcloud run services update-traffic sentinela-backend \
  --to-revisions=sentinela-backend-00002-abc=100 \
  --region=southamerica-east1
```

---

## 📈 Scaling & Performance

### Auto-scaling Configurado

- **Min Instances:** 1 (para evitar cold start)
- **Max Instances:** 10
- **CPU:** 1000m (1 vCPU)
- **Memory:** 512Mi
- **Timeout:** 300s

### Performance Optimizations

**Backend:**
- Async processing com BackgroundTasks
- Connection pooling Supabase
- Response caching (adicionar Redis se necessário)

**Edge:**
- YOLOv8 Nano (modelo mais rápido)
- OpenVINO INT8 quantization
- Frame skip (processar 1 a cada 2 frames)

**Mobile:**
- Image caching com `cached_network_image`
- Lazy loading de listas
- Video streaming (não baixar todo o vídeo)

---

## 🛠️ Troubleshooting

### Backend não responde

```bash
# Verificar status
gcloud run services describe sentinela-backend --region=southamerica-east1

# Verificar logs
gcloud run logs read sentinela-backend --region=southamerica-east1 --limit=100

# Forçar novo deploy
gcloud run services update sentinela-backend --region=southamerica-east1
```

### Edge Node não conecta MQTT

```bash
# Verificar containers
docker ps
docker logs sentinela_mqtt

# Restart stack
cd infra
docker-compose restart

# Teste manual MQTT
mosquitto_pub -h localhost -t 'test' -m 'hello'
mosquitto_sub -h localhost -t '#' -v
```

### Mobile App não recebe notificações

1. Verificar FCM token no Firebase Console
2. Verificar permissões (Android Manifest / iOS Info.plist)
3. Testar envio manual via Firebase Console
4. Verificar logs: `flutter logs`

---

## 📚 Recursos Adicionais

- [Supabase Docs](https://supabase.com/docs)
- [Cloud Run Docs](https://cloud.google.com/run/docs)
- [Vertex AI Docs](https://cloud.google.com/vertex-ai/docs)
- [Flutter Deployment](https://docs.flutter.dev/deployment)
- [Terraform Google Provider](https://registry.terraform.io/providers/hashicorp/google/latest/docs)

---

## 👥 Suporte

Para questões técnicas:
- Email: devops@sentinela.ai
- Slack: #sentinela-support
- Documentação interna: wiki.sentinela.ai
