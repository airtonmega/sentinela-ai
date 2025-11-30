# Build Script - Mobile App APK

$env:SUPABASE_URL="https://edxwphibbyssoucrplim.supabase.co"
$env:SUPABASE_ANON_KEY="eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImVkeHdwaGliYnlzc291Y3JwbGltIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjQ0NzgxNTIsImV4cCI6MjA4MDA1NDE1Mn0.vP7qsIvuJO8HgLy3mCeJQH0CfJ8qBO5xvzFfvwzOWZ0"
$env:BACKEND_URL="https://sentinela-backend-118183776802.southamerica-east1.run.app"

Write-Host "=== Building Sentinela AI Mobile App ===" -ForegroundColor Green

flutter clean
flutter pub get

flutter build apk --release `
  --dart-define=ENV=production `
  --dart-define=SUPABASE_URL=$env:SUPABASE_URL `
  --dart-define=SUPABASE_ANON_KEY=$env:SUPABASE_ANON_KEY `
  --dart-define=BACKEND_URL=$env:BACKEND_URL

Write-Host ""
Write-Host "✅ Build Complete!" -ForegroundColor Green  
Write-Host "APK: build\app\outputs\flutter-apk\app-release.apk" -ForegroundColor Cyan
