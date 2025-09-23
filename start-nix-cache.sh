#!/bin/bash
# Start Nix Binary Cache SSH Tunnel
# Usage: ./start-nix-cache.sh [azure_host] [azure_user] [cache_port]

set -euo pipefail

# Configuration with defaults
AZURE_HOST="${1:-${AZURE_CACHE_HOST:-}}"
AZURE_USER="${2:-${AZURE_CACHE_USER:-}}"
CACHE_PORT="${3:-${AZURE_CACHE_PORT:-$((RANDOM % 10000 + 20000))}}"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_status() {
    local color=$1
    local message=$2
    echo -e "${color}${message}${NC}"
}

# Function to show usage
usage() {
    echo "Usage: $0 [azure_host] [azure_user] [cache_port]"
    echo ""
    echo "Arguments:"
    echo "  azure_host  - IP address or hostname of your Azure VM"
    echo "  azure_user  - Username for SSH connection"
    echo "  cache_port  - Port for the binary cache (default: random 20000-29999)"
    echo ""
    echo "Environment variables:"
    echo "  AZURE_CACHE_HOST - Default Azure VM host"
    echo "  AZURE_CACHE_USER - Default SSH username"
    echo "  AZURE_CACHE_PORT - Default cache port"
    echo ""
    echo "Examples:"
    echo "  $0 your-azure-vm-ip your-username"
    echo "  AZURE_CACHE_HOST=your-azure-vm-ip AZURE_CACHE_USER=your-username $0"
}

# Check if required parameters are provided
if [[ -z "${AZURE_HOST}" || -z "${AZURE_USER}" ]]; then
    print_status $RED "Error: Missing required parameters"
    echo ""
    usage
    exit 1
fi

print_status $BLUE "🚀 Starting Nix Binary Cache SSH Tunnel"
echo "Host: ${AZURE_HOST}"
echo "User: ${AZURE_USER}"
echo "Port: ${CACHE_PORT}"
echo ""

# Check if tunnel already exists
if pgrep -f "ssh.*${CACHE_PORT}" > /dev/null; then
    print_status $YELLOW "⚠️  SSH tunnel already running on port ${CACHE_PORT}"
    print_status $BLUE "Checking if cache is accessible..."
    
    if curl -s --connect-timeout 5 http://localhost:${CACHE_PORT}/nix-cache-info > /dev/null; then
        print_status $GREEN "✅ Binary cache is already accessible at http://localhost:${CACHE_PORT}"
        exit 0
    else
        print_status $YELLOW "⚠️  Tunnel exists but cache is not responding, restarting..."
        pkill -f "ssh.*${CACHE_PORT}"
        sleep 2
    fi
fi

# Test SSH connectivity first
print_status $BLUE "🔍 Testing SSH connectivity to ${AZURE_USER}@${AZURE_HOST}..."
if ! ssh -o ConnectTimeout=10 -o BatchMode=yes ${AZURE_USER}@${AZURE_HOST} "echo 'SSH connection successful'" > /dev/null 2>&1; then
    print_status $RED "❌ Failed to connect to ${AZURE_USER}@${AZURE_HOST}"
    print_status $YELLOW "Please check:"
    echo "  - SSH key is configured correctly"
    echo "  - Azure VM is running and accessible"
    echo "  - Username and hostname are correct"
    exit 1
fi

print_status $GREEN "✅ SSH connection successful"

# Check if nix-serve is running on Azure VM
print_status $BLUE "🔍 Checking if nix-serve is running on Azure VM..."
if ! ssh ${AZURE_USER}@${AZURE_HOST} "curl -s --connect-timeout 5 http://localhost:${CACHE_PORT}/nix-cache-info" > /dev/null 2>&1; then
    print_status $YELLOW "⚠️  nix-serve not running on Azure VM, starting it..."
    
    # Start nix-serve on Azure VM
    ssh ${AZURE_USER}@${AZURE_HOST} "
        pkill nix-serve 2>/dev/null || true
        sleep 2
        nix-serve --listen 127.0.0.1:${CACHE_PORT} --verbose &
        sleep 3
    "
    
    # Verify nix-serve started
    if ! ssh ${AZURE_USER}@${AZURE_HOST} "curl -s --connect-timeout 5 http://localhost:${CACHE_PORT}/nix-cache-info" > /dev/null 2>&1; then
        print_status $RED "❌ Failed to start nix-serve on Azure VM"
        exit 1
    fi
fi

print_status $GREEN "✅ nix-serve is running on Azure VM"

# Start SSH tunnel
print_status $BLUE "🔗 Starting SSH tunnel..."
ssh -L ${CACHE_PORT}:127.0.0.1:${CACHE_PORT} -N ${AZURE_USER}@${AZURE_HOST} &
TUNNEL_PID=$!

# Wait for tunnel to establish
sleep 3

# Test tunnel connectivity
print_status $BLUE "🔍 Testing tunnel connectivity..."
if curl -s --connect-timeout 5 http://localhost:${CACHE_PORT}/nix-cache-info > /dev/null; then
    print_status $GREEN "✅ Binary cache is accessible at http://localhost:${CACHE_PORT}"
    
    # Show cache info
    print_status $BLUE "📊 Cache Information:"
    curl -s http://localhost:${CACHE_PORT}/nix-cache-info | while read line; do
        echo "  ${line}"
    done
    
    echo ""
    print_status $GREEN "🎉 Nix Binary Cache is ready to use!"
    print_status $BLUE "💡 To stop the cache, run: ./stop-nix-cache.sh"
    
else
    print_status $RED "❌ Failed to connect to binary cache through tunnel"
    kill $TUNNEL_PID 2>/dev/null || true
    exit 1
fi
