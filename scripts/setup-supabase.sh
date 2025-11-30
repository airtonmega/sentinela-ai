#!/usr/bin/env bash

###############################################################################
# Sentinela AI - Supabase Setup Script
# Author: DevOps Team
# Description: Automated Supabase database setup
###############################################################################

set -euo pipefail

readonly SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
readonly PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
readonly SQL_SCHEMA="$PROJECT_ROOT/infra/supabase-schema.sql"

# Colors
readonly GREEN='\033[0;32m'
readonly BLUE='\033[0;34m'
readonly YELLOW='\033[1;33m'
readonly NC='\033[0m'

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

main() {
    log_info "Supabase Setup Script"
    echo "================================================"
    
    if [ ! -f "$SQL_SCHEMA" ]; then
        echo "Error: SQL schema file not found at $SQL_SCHEMA"
        exit 1
    fi
    
    log_info "Please ensure you have:"
    echo "  1. Created a Supabase project at https://supabase.com"
    echo "  2. Have the project URL and service_role key ready"
    echo ""
    
    read -p "Enter your Supabase Project URL: " SUPABASE_URL
    read -sp "Enter your Supabase Service Role Key: " SUPABASE_SERVICE_KEY
    echo ""
    
    log_info "Executing SQL schema..."
    
    # Use psql or supabase CLI to execute
    if command -v supabase &> /dev/null; then
        supabase db push --db-url="$SUPABASE_URL" -p "$SUPABASE_SERVICE_KEY"
    else
        log_warning "Supabase CLI not found. Please execute the SQL manually:"
        echo "  1. Go to your Supabase project SQL Editor"
        echo "  2. Copy contents from: $SQL_SCHEMA"
        echo "  3. Execute the SQL"
    fi
    
    log_info "Creating Storage Bucket..."
    echo "  1. Go to Storage in your Supabase dashboard"
    echo "  2. Create bucket named: alert-clips"
    echo "  3. Set to Public or configure RLS policies"
    
    log_success "Setup instructions completed!"
    echo ""
    echo "Next steps:"
    echo "  1. Copy SUPABASE_URL and SUPABASE_ANON_KEY"
    echo "  2. Update backend-api/.env"
    echo "  3. Update mobile-app build config"
}

main "$@"
