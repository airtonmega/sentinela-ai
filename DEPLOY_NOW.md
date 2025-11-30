# 🚀 Guia de Deployment Passo-a-Passo

Este guia vai te ajudar a fazer o deployment completo do Sentinela AI **AGORA**, usando apenas as ferramentas que você já tem instaladas.

---

## Passo 1: Criar Projeto GCP (5 min)

### 1.1 Listar projetos existentes

```bash
gcloud projects list
```

### 1.2 Criar novo projeto (se necessário)

```bash
# Gerar ID único
$PROJECT_ID = "sentinela-ai-prod-$(Get-Date -Format 'yyyyMMdd')"
echo $PROJECT_ID

# Criar projeto
gcloud projects create $PROJECT_ID --name="Sentinela AI Production"

# Configurar como padrão
gcloud config set project $PROJECT_ID
```

### 1.3 Habilitar Billing

```powershell
# Listar billing accounts
gcloud billing accounts list

# Copiar BILLING_ACCOUNT_ID e executar:
gcloud billing projects link $PROJECT_ID --billing-account="XXXXXX-XXXXXX-XXXXXX"
```

### 1.4 Habilitar APIs necessárias

```bash
gcloud services enable \
  run.googleapis.com \
  aiplatform.googleapis.com \
  artifactregistry.googleapis.com \
  cloudbuild.googleapis.com \
  secretmanager.googleapis.com
```

**Tempo:** ~5 minutos (APIs levam 1-2 min para ativar)

---

## Passo 2: Setup Supabase (10 min)

### 2.1 Criar Projeto Supabase

1. Abrir navegador: https://supabase.com
2. Sign in com Google (airtondtv@gmail.com)
3. Click "New Project"
4. Preencher:
   - **Name:** sentinela-ai-prod
   - **Database Password:** (criar senha forte, anotar!)
   - **Region:** South America (São Paulo)
   - **Pricing Plan:** Free (por enquanto)
5. Click "Create new project"
6. Aguardar ~2 minutos (provisioning)

### 2.2 Executar Schema SQL

1. No Supabase, menu lateral: **SQL Editor**
2. Click "New Query"
3. Abrir arquivo local: `e:\Tendencia\SaasMonitoramento\sentinela-ai\infra\supabase-schema.sql`
4. Copiar TODO o conteúdo
5. Colar no SQL Editor
6. Click "Run" (ou F5)
7. Verificar: "Success. No rows returned"

### 2.3 Criar Storage Bucket

1. Menu lateral: **Storage**
2. Click "New Bucket"
3. Preencher:
   - **Name:** alert-clips
   - **Public bucket:** ✅ YES
4. Click "Create Bucket"

### 2.4 Copiar Credenciais

1. Menu lateral: **Settings** → **API**
2. Copiar e anotar:
   - **Project URL:** `https://xxxxx.supabase.co`
   - **anon public:** `eyJhbGciOi...` (chave pública)
   - **service_role:** `eyJhbGciOi...` (chave secreta)

**Tempo:** ~10 minutos

---

## Passo 3: Configurar Backend Localmente (3 min)

### 3.1 Criar ambiente virtual Python

```powershell
cd e:\Tendencia\SaasMonitoramento\sentinela-ai\backend-api

# Criar venv
python -m venv venv

# Ativar
.\venv\Scripts\Activate.ps1

# Instalar dependências
pip install -r requirements.txt
```

### 3.2 Configurar .env

```powershell
# Copiar template
Copy-Item .env.example .env

# Editar .env (usar Notepad ou VS Code)
notepad .env
```

Preencher com valores do Supabase:

```env
SUPABASE_URL=https://xxxxx.supabase.co
SUPABASE_KEY=eyJhbG...  # service_role key
GCP_PROJECT_ID=sentinela-ai-prod-20241129
GCP_LOCATION=us-central1
ENV=development
```

### 3.3 Testar Backend Local

```powershell
# Executar
uvicorn main:app --reload --host 0.0.0.0 --port 8080
```

Abrir navegador: http://localhost:8080

Deve retornar:
```json
{
  "status": "ok",
  "service": "Sentinela AI Backend",
  "timestamp": "...",
  "features": {
    "vertex_ai": true,
    "supabase": true,
    "firebase_fcm": false
  }
}
```

✅ **Backend local funcionando!**

**Tempo:** ~3 minutos

---

## Passo 4: Deploy Backend no Cloud Run (10 min)

### 4.1 Criar Artifact Registry

```powershell
$PROJECT_ID = (gcloud config get-value project)
$REGION = "southamerica-east1"

gcloud artifacts repositories create sentinela-backend `
  --repository-format=docker `
  --location=$REGION `
  --description="Sentinela AI Backend Images"
```

### 4.2 Configurar Docker auth

```powershell
gcloud auth configure-docker ${REGION}-docker.pkg.dev
```

### 4.3 Build & Push imagem

```powershell
cd e:\Tendencia\SaasMonitoramento\sentinela-ai\backend-api

# Build
$IMAGE_NAME = "${REGION}-docker.pkg.dev/${PROJECT_ID}/sentinela-backend/backend:latest"

docker build -t $IMAGE_NAME .

# Push
docker push $IMAGE_NAME
```

**⚠️ Se Docker não estiver instalado:**

Usar Cloud Build ao invés:

```powershell
gcloud builds submit --tag ${REGION}-docker.pkg.dev/${PROJECT_ID}/sentinela-backend/backend:latest
```

### 4.4 Criar Secrets

```powershell
# Criar secrets do Supabase
echo -n "https://xxxxx.supabase.co" | gcloud secrets create supabase-url --data-file=-
echo -n "eyJhbG..." | gcloud secrets create supabase-key --data-file=-

# Dar permissão para Cloud Run
$PROJECT_NUMBER = (gcloud projects describe $PROJECT_ID --format="value(projectNumber)")
gcloud secrets add-iam-policy-binding supabase-url `
  --member="serviceAccount:${PROJECT_NUMBER}-compute@developer.gserviceaccount.com" `
  --role="roles/secretmanager.secretAccessor"

gcloud secrets add-iam-policy-binding supabase-key `
  --member="serviceAccount:${PROJECT_NUMBER}-compute@developer.gserviceaccount.com" `
  --role="roles/secretmanager.secretAccessor"
```

### 4.5 Deploy no Cloud Run

```powershell
gcloud run deploy sentinela-backend `
  --image ${IMAGE_NAME} `
  --region ${REGION} `
  --platform managed `
  --allow-unauthenticated `
  --set-env-vars="GCP_PROJECT_ID=${PROJECT_ID},GCP_LOCATION=us-central1" `
  --set-secrets="SUPABASE_URL=supabase-url:latest,SUPABASE_KEY=supabase-key:latest" `
  --memory 512Mi `
  --cpu 1 `
  --min-instances 0 `
  --max-instances 10 `
  --timeout 300
```

### 4.6 Obter URL e testar

```powershell
$BACKEND_URL = (gcloud run services describe sentinela-backend --region=${REGION} --format="value(status.url)")
echo "Backend URL: $BACKEND_URL"

# Testar
curl $BACKEND_URL
```

Deve retornar JSON com status "ok"!

✅ **Backend deployado no Cloud Run!**

**Tempo:** ~10 minutos (ou 15 se usar Cloud Build)

---

## Passo 5: Configurar Mobile App (Build depois)

```powershell
cd e:\Tendencia\SaasMonitoramento\sentinela-ai\mobile-app

# Salvar variáveis para uso futuro
@"
SUPABASE_URL=https://xxxxx.supabase.co
SUPABASE_ANON_KEY=eyJhbG...  # anon public key
BACKEND_URL=$BACKEND_URL
SENTRY_DSN=
"@ | Out-File -FilePath .env
```

⚠️ Build APK requer Flutter (ver `FLUTTER_SETUP.md`)

---

## ✅ Checklist Final

- [ ] Projeto GCP criado e billing habilitado
- [ ] APIs habilitadas (Run, AI Platform, etc)
- [ ] Projeto Supabase criado
- [ ] Schema SQL executado
- [ ] Bucket `alert-clips` criado
- [ ] Credenciais Supabase copiadas
- [ ] Backend local testado (opcional)
- [ ] Artifact Registry criado
- [ ] Secrets configurados
- [ ] Backend deployado no Cloud Run
- [ ] URL do backend testada

---

## 🎯 Resultado Final

Após completar estes passos, você terá:

✅ **Backend API rodando em produção** no Google Cloud Run  
✅ **Banco de dados PostgreSQL** configurado no Supabase  
✅ **Storage** para vídeos de alertas  
✅ **API URL** pronta para integração com Edge Node e Mobile App

**Próximo passo:** Instalar Docker para Edge Node local

---

## 📞 Troubleshooting

### Erro: "Permission denied"
```powershell
# Autenticar novamente
gcloud auth login
gcloud auth application-default login
```

### Erro: "API not enabled"
```powershell
# Habilitar APIs novamente
gcloud services enable run.googleapis.com
gcloud services enable aiplatform.googleapis.com
```

### Erro: "Billing not enabled"
```powershell
# Verificar billing
gcloud billing accounts list
gcloud billing projects link $PROJECT_ID --billing-account=XXXXXX
```

### Erro no SQL Editor do Supabase
- Verificar se copiou TODO o conteúdo do arquivo
- Executar em partes menores se necessário
- Verificar se não há erros de sintaxe (encoding)

---

**Tempo total:** 25-30 minutos  
**Custo:** $0 (free tier GCP + Supabase)
