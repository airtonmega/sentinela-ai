#!/usr/bin/env bash

###############################################################################
# Sentinela AI - Enterprise Deployment Script
# Author: DevOps Team
# Description: Automated deployment for Backend API to Google Cloud Run
###############################################################################

set -euo pipefail  # Exit on error, undefined vars, pipe failures

# Colors for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m' # No Color

# Configuration
readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
readonly BACKEND_DIR="$PROJECT_ROOT/backend-api"

# GCP Configuration (can be overridden via env vars)
GCP_PROJECT_ID="${GCP_PROJECT_ID:-sentinela-ai-prod}"
GCP_REGION="${GCP_REGION:-southamerica-east1}"
SERVICE_NAME="${SERVICE_NAME:-sentinela-backend}"
DOCKER_REGISTRY="${DOCKER_REGISTRY:-$GCP_REGION-docker.pkg.dev}"
REPOSITORY_NAME="${REPOSITORY_NAME:-sentinela-docker}"

# Runtime Configuration
MIN_INSTANCES="${MIN_INSTANCES:-1}"
MAX_INSTANCES="${MAX_INSTANCES:-10}"
MEMORY="${MEMORY:-512Mi}"
CPU="${CPU:-1}"
TIMEOUT="${TIMEOUT:-300}"

###############################################################################
# Helper Functions
###############################################################################

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

check_dependencies() {
    log_info "Checking dependencies..."
    
    local deps=("gcloud" "docker")
    local missing=()
    
    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &> /dev/null; then
            missing+=("$dep")
        fi
    done
    
    if [ ${#missing[@]} -ne 0 ]; then
        log_error "Missing dependencies: ${missing[*]}"
        exit 1
    fi
    
    log_success "All dependencies installed"
}

authenticate_gcp() {
    log_info "Authenticating with GCP..."
    
    # Check if already authenticated
    if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" &> /dev/null; then
        gcloud auth login
    fi
    
    # Set project
    gcloud config set project "$GCP_PROJECT_ID"
    
    log_success "Authenticated as $(gcloud config get-value account)"
}

enable_apis() {
    log_info "Enabling required GCP APIs..."
    
    local apis=(
        "run.googleapis.com"
        "aiplatform.googleapis.com"
        "artifactregistry.googleapis.com"
        "cloudbuild.googleapis.com"
        "secretmanager.googleapis.com"
    )
    
    for api in "${apis[@]}"; do
        gcloud services enable "$api" --project="$GCP_PROJECT_ID" || true
    done
    
    log_success "APIs enabled"
}

create_artifact_registry() {
    log_info "Creating Artifact Registry repository..."
    
    if gcloud artifacts repositories describe "$REPOSITORY_NAME" \
        --location="$GCP_REGION" &> /dev/null; then
        log_warning "Repository already exists"
    else
        gcloud artifacts repositories create "$REPOSITORY_NAME" \
            --repository-format=docker \
            --location="$GCP_REGION" \
            --description="Docker images for Sentinela AI"
        log_success "Repository created"
    fi
    
    # Configure Docker auth
    gcloud auth configure-docker "$DOCKER_REGISTRY" --quiet
}

build_and_push_image() {
    log_info "Building Docker image..."
    
    local image_tag="$DOCKER_REGISTRY/$GCP_PROJECT_ID/$REPOSITORY_NAME/$SERVICE_NAME:latest"
    local git_sha=$(git rev-parse --short HEAD 2>/dev/null || echo "local")
    local versioned_tag="$DOCKER_REGISTRY/$GCP_PROJECT_ID/$REPOSITORY_NAME/$SERVICE_NAME:$git_sha"
    
    cd "$BACKEND_DIR"
    
    # Build with Cloud Build (faster, includes caching)
    gcloud builds submit \
        --tag="$image_tag" \
        --tag="$versioned_tag" \
        --timeout=20m \
        .
    
    log_success "Image built and pushed: $image_tag"
    echo "$image_tag"
}

create_secrets() {
    log_info "Creating secrets in Secret Manager..."
    
    # Example: create secrets (replace with actual values)
    local secrets=(
        "SUPABASE_URL"
        "SUPABASE_KEY"
    )
    
    for secret in "${secrets[@]}"; do
        if ! gcloud secrets describe "$secret" --project="$GCP_PROJECT_ID" &> /dev/null; then
            log_warning "Secret $secret not found. Please create it manually:"
            echo "  echo -n 'YOUR_VALUE' | gcloud secrets create $secret --data-file=-"
        fi
    done
}

deploy_to_cloud_run() {
    local image_tag=$1
    
    log_info "Deploying to Cloud Run..."
    
    gcloud run deploy "$SERVICE_NAME" \
        --image="$image_tag" \
        --platform=managed \
        --region="$GCP_REGION" \
        --allow-unauthenticated \
        --min-instances="$MIN_INSTANCES" \
        --max-instances="$MAX_INSTANCES" \
        --memory="$MEMORY" \
        --cpu="$CPU" \
        --timeout="$TIMEOUT" \
        --set-env-vars="GCP_PROJECT_ID=$GCP_PROJECT_ID,GCP_LOCATION=us-central1" \
        --set-secrets="SUPABASE_URL=SUPABASE_URL:latest,SUPABASE_KEY=SUPABASE_KEY:latest" \
        --service-account="sentinela-backend-sa@$GCP_PROJECT_ID.iam.gserviceaccount.com" \
        --port=8080
    
    local service_url=$(gcloud run services describe "$SERVICE_NAME" \
        --platform=managed \
        --region="$GCP_REGION" \
        --format="value(status.url)")
    
    log_success "Deployed successfully!"
    echo -e "${GREEN}Service URL: $service_url${NC}"
}

run_health_check() {
    local service_url=$1
    
    log_info "Running health check..."
    
    local response=$(curl -s -o /dev/null -w "%{http_code}" "$service_url/" || echo "000")
    
    if [ "$response" == "200" ]; then
        log_success "Health check passed (HTTP $response)"
    else
        log_error "Health check failed (HTTP $response)"
        exit 1
    fi
}

###############################################################################
# Main Execution
###############################################################################

main() {
    log_info "Starting Sentinela AI Backend Deployment"
    echo "================================================"
    echo "Project: $GCP_PROJECT_ID"
    echo "Region: $GCP_REGION"
    echo "Service: $SERVICE_NAME"
    echo "================================================"
    
    check_dependencies
    authenticate_gcp
    enable_apis
    create_artifact_registry
    create_secrets
    
    local image_tag=$(build_and_push_image)
    deploy_to_cloud_run "$image_tag"
    
    local service_url=$(gcloud run services describe "$SERVICE_NAME" \
        --platform=managed \
        --region="$GCP_REGION" \
        --format="value(status.url)")
    
    run_health_check "$service_url"
    
    log_success "Deployment completed successfully! 🎉"
    echo ""
    echo "Next steps:"
    echo "  1. Update Edge Node with new backend URL: $service_url"
    echo "  2. Update Mobile App environment variables"
    echo "  3. Monitor logs: gcloud run logs read $SERVICE_NAME --region=$GCP_REGION"
}

# Run main function
main "$@"
