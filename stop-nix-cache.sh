#!/bin/bash
# Stop Nix Binary Cache SSH Tunnel
# Usage: ./stop-nix-cache.sh [cache_port]

set -euo pipefail

# Configuration with defaults
CACHE_PORT="${1:-${AZURE_CACHE_PORT:-$((RANDOM % 10000 + 20000))}}"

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
    echo "Usage: $0 [cache_port]"
    echo ""
    echo "Arguments:"
    echo "  cache_port  - Port for the binary cache (default: random 20000-29999)"
    echo ""
    echo "Environment variables:"
    echo "  AZURE_CACHE_PORT - Default cache port"
    echo ""
    echo "Examples:"
    echo "  $0"
    echo "  AZURE_CACHE_PORT=25000 $0"
}

print_status $BLUE "🛑 Stopping Nix Binary Cache SSH Tunnel"
echo "Port: ${CACHE_PORT}"
echo ""

# Check if tunnel is running
if ! pgrep -f "ssh.*${CACHE_PORT}" > /dev/null; then
    print_status $YELLOW "⚠️  No SSH tunnel found running on port ${CACHE_PORT}"
    exit 0
fi

# Show running tunnel processes
print_status $BLUE "🔍 Found running SSH tunnel(s):"
pgrep -f "ssh.*${CACHE_PORT}" | while read pid; do
    echo "  PID: ${pid}"
    ps -p ${pid} -o pid,ppid,cmd --no-headers | sed 's/^/    /'
done

# Kill SSH tunnel processes
print_status $BLUE "🔪 Stopping SSH tunnel processes..."
pkill -f "ssh.*${CACHE_PORT}"

# Wait for processes to stop
sleep 2

# Verify tunnel is stopped
if pgrep -f "ssh.*${CACHE_PORT}" > /dev/null; then
    print_status $YELLOW "⚠️  Some tunnel processes may still be running"
    print_status $BLUE "🔍 Remaining processes:"
    pgrep -f "ssh.*${CACHE_PORT}" | while read pid; do
        echo "  PID: ${pid}"
        ps -p ${pid} -o pid,ppid,cmd --no-headers | sed 's/^/    /'
    done
    
    print_status $YELLOW "💡 You may need to kill them manually:"
    pgrep -f "ssh.*${CACHE_PORT}" | while read pid; do
        echo "  kill ${pid}"
    done
else
    print_status $GREEN "✅ SSH tunnel stopped successfully"
fi

# Test if cache is no longer accessible
print_status $BLUE "🔍 Verifying cache is no longer accessible..."
if curl -s --connect-timeout 2 http://localhost:${CACHE_PORT}/nix-cache-info > /dev/null 2>&1; then
    print_status $YELLOW "⚠️  Cache is still accessible - tunnel may not have stopped completely"
else
    print_status $GREEN "✅ Cache is no longer accessible"
fi

echo ""
print_status $GREEN "🎉 Nix Binary Cache SSH Tunnel stopped!"
print_status $BLUE "💡 To restart the cache, run: ./start-nix-cache.sh"
