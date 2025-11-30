#!/usr/bin/env bash

###############################################################################
# Check Prerequisites - Sentinela AI
###############################################################################

set -euo pipefail

readonly GREEN='\033[0;32m'
readonly RED='\033[0;31m'
readonly YELLOW='\033[1;33m'
readonly NC='\033[0m'

check_command() {
    local cmd=$1
    local install_url=$2
    
    if command -v "$cmd" &> /dev/null; then
        echo -e "${GREEN}✓${NC} $cmd installed ($(command -v $cmd))"
        if [ "$cmd" == "gcloud" ]; then
            gcloud version | head -1
        elif [ "$cmd" == "terraform" ]; then
            terraform version | head -1
        elif [ "$cmd" == "flutter" ]; then
            flutter --version | head -1
        fi
        return 0
    else
        echo -e "${RED}✗${NC} $cmd NOT installed"
        echo "  Install from: $install_url"
        return 1
    fi
}

main() {
    echo "=== Prerequisites Check ==="
    echo ""
    
    local failed=0
    
    # Essential tools
    check_command "gcloud" "https://cloud.google.com/sdk/docs/install" || ((failed++))
    check_command "docker" "https://docs.docker.com/get-docker/" || ((failed++))
    check_command "git" "https://git-scm.com/downloads" || ((failed++))
    
    # Optional but recommended
    echo ""
    echo "Optional tools:"
    check_command "terraform" "https://developer.hashicorp.com/terraform/install" || true
    check_command "flutter" "https://docs.flutter.dev/get-started/install" || true
    check_command "python3" "https://www.python.org/downloads/" || true
    
    # Check Docker daemon
    echo ""
    if docker ps &> /dev/null; then
        echo -e "${GREEN}✓${NC} Docker daemon running"
    else
        echo -e "${YELLOW}⚠${NC} Docker daemon not running (required for backend builds)"
    fi
    
    # Check gcloud authentication
    echo ""
    if gcloud auth list --filter=status:ACTIVE --format="value(account)" &> /dev/null; then
        echo -e "${GREEN}✓${NC} gcloud authenticated as: $(gcloud config get-value account)"
    else
        echo -e "${YELLOW}⚠${NC} gcloud not authenticated (run: gcloud auth login)"
    fi
    
    echo ""
    if [ $failed -eq 0 ]; then
        echo -e "${GREEN}All essential tools installed!${NC}"
        exit 0
    else
        echo -e "${RED}Missing $failed essential tool(s)${NC}"
        exit 1
    fi
}

main "$@"
