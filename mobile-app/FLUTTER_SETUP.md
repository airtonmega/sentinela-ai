# Sentinela AI Mobile - Flutter Setup Alternativo

## 🎯 Problema
Flutter SDK não está instalado no Windows, impedindo a geração da estrutura nativa Android/iOS.

## ✅ Soluções (3 Opções)

---

## Opção 1: Flutter via Docker (SEM INSTALAR LOCALMENTE)

### Vantagens
- ✅ Não precisa instalar Flutter no Windows
- ✅ Rápido e isolado
- ✅ Sempre versão atualizada

### Passo a Passo

```powershell
# 1. Navegar para o projeto
cd e:\Tendencia\SaasMonitoramento\sentinela-ai\mobile-app

# 2. Executar Flutter via Docker
docker run --rm `
  -v ${PWD}:/app `
  -w /app `
  cirrusci/flutter:stable `
  flutter create --org com.sentinela --platforms android,ios .

# 3. Aceitar sobrescrever arquivos auto-gerados
# (Arquivos em lib/ serão preservados)

# 4. Instalar dependências
docker run --rm `
  -v ${PWD}:/app `
  -w /app `
  cirrusci/flutter:stable `
  flutter pub get

# 5. Analisar código
docker run --rm `
  -v ${PWD}:/app `
  -w /app `
  cirrusci/flutter:stable `
  flutter analyze

# 6. Build APK
docker run --rm `
  -v ${PWD}:/app `
  -w /app `
  -e SUPABASE_URL="https://xxx.supabase.co" `
  -e SUPABASE_ANON_KEY="eyJ..." `
  -e BACKEND_URL="https://sentinela-backend-xxx.run.app" `
  cirrusci/flutter:stable `
  flutter build apk --release `
    --dart-define=ENV=production `
    --dart-define=SUPABASE_URL=$SUPABASE_URL `
    --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY `
    --dart-define=BACKEND_URL=$BACKEND_URL

# APK gerado em: build/app/outputs/flutter-apk/app-release.apk
```

---

## Opção 2: GitHub Codespaces (ONLINE, GRÁTIS)

### Vantagens
- ✅ Flutter pré-instalado
- ✅ VS Code online
- ✅ 60 horas grátis/mês (GitHub Free)

### Passo a Passo

```bash
# 1. Push código para GitHub
cd e:\Tendencia\SaasMonitoramento\sentinela-ai
git init
git add .
git commit -m "Initial commit"
git remote add origin https://github.com/seu-usuario/sentinela-ai.git
git push -u origin main

# 2. Abrir Codespace
# GitHub.com → Repositório → Code → Codespaces → Create

# 3. No terminal do Codespace
cd mobile-app
flutter create --org com.sentinela --platforms android,ios .
flutter pub get
flutter analyze

# 4. Build APK
flutter build apk --release \
  --dart-define=ENV=production \
  --dart-define=SUPABASE_URL="https://xxx.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="eyJ..." \
  --dart-define=BACKEND_URL="https://sentinela-backend-xxx.run.app"

# 5. Download APK
# Files → build/app/outputs/flutter-apk/app-release.apk
# Botão direito → Download
```

---

## Opção 3: Instalar Flutter no Windows

### Vantagens
- ✅ Desenvolvimento local completo
- ✅ Hot reload durante desenvolvimento
- ✅ Debugging nativo

### Passo a Passo

```powershell
# 1. Download Flutter SDK
# https://docs.flutter.dev/get-started/install/windows
# Baixar ZIP e extrair em C:\flutter

# 2. Adicionar ao PATH (PowerShell Admin)
[Environment]::SetEnvironmentVariable(
    "Path",
    $env:Path + ";C:\flutter\bin",
    "Machine"
)

# 3. Reiniciar terminal e verificar
flutter doctor

# 4. Instalar Android Studio (opcional, mas recomendado)
# https://developer.android.com/studio

# 5. Aceitar licenças Android
flutter doctor --android-licenses

# 6. Gerar estrutura
cd e:\Tendencia\SaasMonitoramento\sentinela-ai\mobile-app
flutter create --org com.sentinela --platforms android,ios .

# 7. Instalar deps
flutter pub get

# 8. Build APK
flutter build apk --release \
  --dart-define=ENV=production \
  --dart-define=SUPABASE_URL="https://xxx.supabase.co" \
  --dart-define=SUPABASE_ANON_KEY="eyJ..." \
  --dart-define=BACKEND_URL="https://sentinela-backend-xxx.run.app"
```

---

## 🔧 Configuração Firebase (Qualquer Opção)

### 1. Firebase Console

```
1. Abrir: https://console.firebase.google.com
2. Criar projeto: "Sentinela AI"
3. Adicionar app Android:
   - Package name: com.sentinela.sentinela_mobile
   - Download google-services.json
4. Copiar para: mobile-app/android/app/google-services.json
```

### 2. Adicionar plugin no build.gradle

Já incluído em: `android/app/build.gradle`

```gradle
// No final do arquivo
apply plugin: 'com.google.gms.google-services'
```

### 3. Adicionar dependency no root build.gradle

Editar `android/build.gradle`:

```gradle
buildscript {
    dependencies {
        classpath 'com.google.gms:google-services:4.4.0'
    }
}
```

---

## 📱 Build APK - Script Completo

Criar arquivo: `mobile-app/build-apk.sh`

```bash
#!/bin/bash

# Variables
SUPABASE_URL=${SUPABASE_URL:-"https://xxx.supabase.co"}
SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY:-"your_anon_key"}
BACKEND_URL=${BACKEND_URL:-"https://sentinela-backend-xxx.run.app"}
SENTRY_DSN=${SENTRY_DSN:-""}

echo "=== Sentinela AI - Build APK ==="
echo "Backend: $BACKEND_URL"
echo "Supabase: $SUPABASE_URL"

# Clean
flutter clean
flutter pub get

# Analyze
flutter analyze

# Test (se houver)
# flutter test

# Build
flutter build apk --release \
  --dart-define=ENV=production \
  --dart-define=SUPABASE_URL=$SUPABASE_URL \
  --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY \
  --dart-define=BACKEND_URL=$BACKEND_URL \
  --dart-define=SENTRY_DSN=$SENTRY_DSN \
  --obfuscate \
  --split-debug-info=build/debug-info

echo ""
echo "✅ Build completo!"
echo "APK: build/app/outputs/flutter-apk/app-release.apk"
echo "Size: $(du -h build/app/outputs/flutter-apk/app-release.apk | cut -f1)"
```

Executar:

```bash
chmod +x build-apk.sh

# Configurar variáveis
export SUPABASE_URL="https://xxx.supabase.co"
export SUPABASE_ANON_KEY="eyJ..."
export BACKEND_URL="https://sentinela-backend-xxx.run.app"

# Build
./build-apk.sh
```

---

## 🎯 Recomendação

Para **desenvolvimento rápido sem instalar Flutter:**

1. **Use Docker** (Opção 1) para gerar estrutura e build APK
2. **Use Codespaces** (Opção 2) se precisar editar código Dart

Para **desenvolvimento contínuo:**

3. **Instale Flutter** (Opção 3) para ter ambiente completo

---

## ✅ Próximo Passo Imediato

```powershell
# Executar AGORA (Windows PowerShell)
cd e:\Tendencia\SaasMonitoramento\sentinela-ai\mobile-app

docker run --rm `
  -v ${PWD}:/app `
  -w /app `
  cirrusci/flutter:stable `
  flutter create --org com.sentinela --platforms android,ios .
```

**Tempo estimado:** 2-3 minutos

Isso completará 100% do projeto! 🚀
