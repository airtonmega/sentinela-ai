#!/usr/bin/env bash

###############################################################################
# Sentinela AI - GCP Project Setup Script
# Automated GCP project creation and configuration
###############################################################################

set -euo pipefail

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
PROJECT_ID="${GCP_PROJECT_ID:-sentinela-ai-prod-$(date +%s)}"
PROJECT_NAME="Sentinela AI Production"
REGION="southamerica-east1"
ZONE="southamerica-east1-a"

main() {
    log_info "=== Sentinela AI - GCP Setup ==="
    echo "Project ID: $PROJECT_ID"
    echo "Region: $REGION"
    echo ""
    
    # Check gcloud installation
    if ! command -v gcloud &> /dev/null; then
        log_error "gcloud CLI not found. Install from: https://cloud.google.com/sdk/docs/install"
        exit 1
    fi
    
    # Authenticate
    log_info "Authenticating with Google Cloud..."
    gcloud auth login --no-launch-browser || {
        log_warning "Browser login failed. Trying device flow..."
        gcloud auth login
    }
    
    # Application default credentials for Terraform
    log_info "Setting up application default credentials..."
    gcloud auth application-default login
    
    # Create project
    log_info "Creating GCP project: $PROJECT_ID"
    if gcloud projects describe "$PROJECT_ID" &>/dev/null; then
        log_warning "Project already exists"
    else
        gcloud projects create "$PROJECT_ID" \
            --name="$PROJECT_NAME" \
            --set-as-default
        log_success "Project created"
    fi
    
    # Set default project
    gcloud config set project "$PROJECT_ID"
    
    # Enable billing (requires manual selection)
    log_info "Listing billing accounts..."
    gcloud billing accounts list
    
    echo ""
    read -p "Enter billing account ID (format: XXXXXX-XXXXXX-XXXXXX): " BILLING_ACCOUNT
    
    log_info "Linking billing account..."
    gcloud billing projects link "$PROJECT_ID" \
        --billing-account="$BILLING_ACCOUNT"
    
    # Enable required APIs
    log_info "Enabling required APIs (this may take 2-3 minutes)..."
    gcloud services enable \
        run.googleapis.com \
        aiplatform.googleapis.com \
        artifactregistry.googleapis.com \
        cloudbuild.googleapis.com \
        secretmanager.googleapis.com \
        monitoring.googleapis.com \
        logging.googleapis.com \
        compute.googleapis.com \
        --project="$PROJECT_ID"
    
    log_success "APIs enabled"
    
    # Create service account
    log_info "Creating service account for backend..."
    SA_NAME="sentinela-backend-sa"
    SA_EMAIL="$SA_NAME@$PROJECT_ID.iam.gserviceaccount.com"
    
    if gcloud iam service-accounts describe "$SA_EMAIL" --project="$PROJECT_ID" &>/dev/null; then
        log_warning "Service account already exists"
    else
        gcloud iam service-accounts create "$SA_NAME" \
            --display-name="Sentinela Backend Service Account" \
            --project="$PROJECT_ID"
        log_success "Service account created"
    fi
    
    # Grant permissions
    log_info "Granting IAM permissions..."
    for role in \
        "roles/aiplatform.user" \
        "roles/logging.logWriter" \
        "roles/monitoring.metricWriter" \
        "roles/secretmanager.secretAccessor"
    do
        gcloud projects add-iam-policy-binding "$PROJECT_ID" \
            --member="serviceAccount:$SA_EMAIL" \
            --role="$role" \
            --condition=None \
            >/dev/null
    done
    log_success "IAM permissions granted"
    
    # Create service account key for CI/CD
    log_info "Creating service account key for CI/CD..."
    KEY_FILE="sa-key-$PROJECT_ID.json"
    gcloud iam service-accounts keys create "$KEY_FILE" \
        --iam-account="$SA_EMAIL" \
        --project="$PROJECT_ID"
    log_success "Key saved to: $KEY_FILE"
    log_warning "IMPORTANT: Store this key securely! Add to GitHub Secrets as GCP_SA_KEY"
    
    # Create Terraform state bucket
    log_info "Creating Terraform state bucket..."
    BUCKET_NAME="$PROJECT_ID-terraform-state"
    if gsutil ls -b "gs://$BUCKET_NAME" &>/dev/null; then
        log_warning "Bucket already exists"
    else
        gsutil mb -p "$PROJECT_ID" -l "$REGION" "gs://$BUCKET_NAME"
        gsutil versioning set on "gs://$BUCKET_NAME"
        log_success "Terraform state bucket created"
    fi
    
    # Save configuration
    log_info "Saving configuration..."
    cat > gcp-config.env <<EOF
# GCP Configuration - Generated $(date)
export GCP_PROJECT_ID="$PROJECT_ID"
export GCP_REGION="$REGION"
export GCP_ZONE="$ZONE"
export GCP_SA_EMAIL="$SA_EMAIL"
export TF_STATE_BUCKET="$BUCKET_NAME"

# Run this to load config:
# source gcp-config.env
EOF
    
    log_success "Configuration saved to: gcp-config.env"
    
    # Summary
    echo ""
    log_success "=== GCP Setup Complete! ==="
    echo "Project ID: $PROJECT_ID"
    echo "Region: $REGION"
    echo "Service Account: $SA_EMAIL"
    echo "SA Key: $KEY_FILE"
    echo ""
    echo "Next steps:"
    echo "  1. source gcp-config.env"
    echo "  2. Setup Supabase: ./scripts/setup-supabase.sh"
    echo "  3. Deploy with Terraform: cd terraform && terraform apply"
    echo "  4. Or use automated script: ./scripts/deploy-backend.sh"
}

main "$@"
