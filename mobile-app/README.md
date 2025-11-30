# Mobile App - Sentinela AI

## Descrição
Aplicativo móvel Flutter para monitoramento de alertas de segurança em tempo real.

## Features
- ✅ Autenticação com Supabase
- ✅ Stream em tempo real de alertas
- ✅ Player de vídeo (Chewie)
- ✅ Botão de pânico (dispara sirene)
- ✅ UI moderna com Material 3

## Setup

### 1. Instalar Flutter
https://docs.flutter.dev/get-started/install

### 2. Instalar Dependências
```bash
flutter pub get
```

### 3. Configurar Variáveis de Ambiente
Ao rodar, passe as variáveis:

```bash
flutter run \
  --dart-define=SUPABASE_URL=https://xxxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
```

Ou configure no VS Code (`.vscode/launch.json`):

```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "sentinela_mobile",
      "request": "launch",
      "type": "dart",
      "args": [
        "--dart-define=SUPABASE_URL=https://xxxxx.supabase.co",
        "--dart-define=SUPABASE_ANON_KEY=eyJhbG..."
      ]
    }
  ]
}
```

### 4. Rodar
```bash
flutter run
```

## Firebase Cloud Messaging (Notificações Push)

### Android
1. Criar projeto no Firebase Console
2. Baixar `google-services.json` e colocar em `android/app/`
3. Seguir: https://firebase.flutter.dev/docs/messaging/overview

### iOS
1. Configurar APNs no Firebase
2. Baixar `GoogleService-Info.plist` e adicionar ao Xcode

## Build de Produção

### Android
```bash
flutter build apk --release \
  --dart-define=SUPABASE_URL=https://xxxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJhbG...
```

### iOS
```bash
flutter build ios --release \
  --dart-define=SUPABASE_URL=https://xxxxx.supabase.co \
  --dart-define=SUPABASE_ANON_KEY=eyJhbG...
```

## Estrutura
```
lib/
├── main.dart                   # Entry point
├── models/
│   └── alert.dart              # Modelo de dados
├── providers/
│   └── alert_provider.dart     # Riverpod providers
├── screens/
│   ├── login_screen.dart       # Tela de login
│   ├── home_screen.dart        # Feed de alertas
│   └── alert_detail_screen.dart # Detalhes + vídeo
├── services/
│   └── supabase_service.dart   # Cliente Supabase
└── widgets/
    └── alert_card.dart         # Card de alerta
```
