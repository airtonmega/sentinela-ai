#!/bin/bash

###############################################################################
# Build APK - Sentinela AI Mobile
###############################################################################

set -euo pipefail

# Colors
readonly GREEN='\033[0;32m'
readonly BLUE='\033[0;34m'
readonly YELLOW='\033[1;33m'
readonly RED='\033[0;31m'
readonly NC='\033[0m'

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Configuration
SUPABASE_URL=${SUPABASE_URL:-""}
SUPABASE_ANON_KEY=${SUPABASE_ANON_KEY:-""}
BACKEND_URL=${BACKEND_URL:-""}
SENTRY_DSN=${SENTRY_DSN:-""}
ENV=${ENV:-"production"}

main() {
    log_info "=== Sentinela AI - Build APK ==="
    
    # Validate environment variables
    if [ -z "$SUPABASE_URL" ] || [ -z "$SUPABASE_ANON_KEY" ] || [ -z "$BACKEND_URL" ]; then
        log_error "Missing required environment variables:"
        log_error "  SUPABASE_URL=$SUPABASE_URL"
        log_error "  SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"
        log_error "  BACKEND_URL=$BACKEND_URL"
        echo ""
        log_info "Export variables before running:"
        echo "  export SUPABASE_URL=\"https://xxx.supabase.co\""
        echo "  export SUPABASE_ANON_KEY=\"eyJ...\""
        echo "  export BACKEND_URL=\"https://sentinela-backend-xxx.run.app\""
        exit 1
    fi
    
    log_info "Configuration:"
    echo "  Backend: $BACKEND_URL"
    echo "  Supabase: $SUPABASE_URL"
    echo "  Environment: $ENV"
    echo ""
    
    # Check Flutter
    if ! command -v flutter &> /dev/null; then
        log_error "Flutter not found. Install from: https://docs.flutter.dev/get-started/install"
        log_info "Or use Docker: docker run --rm -v \${PWD}:/app -w /app cirrusci/flutter:stable flutter build apk"
        exit 1
    fi
    
    log_info "Flutter version:"
    flutter --version | head -1
    echo ""
    
    # Clean
    log_info "Cleaning previous builds..."
    flutter clean
    
    # Get dependencies
    log_info "Installing dependencies..."
    flutter pub get
    
    # Analyze code
    log_info "Analyzing code..."
    if ! flutter analyze --no-fatal-infos; then
        log_warning "Code analysis found issues (continuing anyway)"
    fi
    
    # Run tests (if any)
    if [ -d "test" ] && [ "$(ls -A test)" ]; then
        log_info "Running tests..."
        flutter test || log_warning "Tests failed (continuing anyway)"
    fi
    
    # Build APK
    log_info "Building release APK..."
    flutter build apk --release \
        --dart-define=ENV="$ENV" \
        --dart-define=SUPABASE_URL="$SUPABASE_URL" \
        --dart-define=SUPABASE_ANON_KEY="$SUPABASE_ANON_KEY" \
        --dart-define=BACKEND_URL="$BACKEND_URL" \
        --dart-define=SENTRY_DSN="$SENTRY_DSN" \
        --obfuscate \
        --split-debug-info=build/debug-info
    
    # Success
    APK_PATH="build/app/outputs/flutter-apk/app-release.apk"
    
    if [ -f "$APK_PATH" ]; then
        APK_SIZE=$(du -h "$APK_PATH" | cut -f1)
        
        echo ""
        log_success "=== Build Completo! ==="
        echo "APK: $APK_PATH"
        echo "Size: $APK_SIZE"
        echo ""
        echo "Install on device:"
        echo "  adb install $APK_PATH"
        echo ""
        echo "Or transfer to device and install manually"
    else
        log_error "APK not found at $APK_PATH"
        exit 1
    fi
}

main "$@"
