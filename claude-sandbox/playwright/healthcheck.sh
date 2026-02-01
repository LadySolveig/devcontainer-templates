#!/bin/bash
set -e

TIMEOUT=5

# Colors for output (only in TTY)
if [ -t 1 ]; then
    GREEN='\033[0;32m'
    RED='\033[0;31m'
    YELLOW='\033[1;33m'
    NC='\033[0m' # No Color
else
    GREEN=''
    RED=''
    YELLOW=''
    NC=''
fi

error_exit() {
    echo -e "${RED}ERROR: $1${NC}" >&2
    exit 1
}

success() {
    echo -e "${GREEN}✓ $1${NC}"
}

# Check 1: Xvfb process
if ! pgrep -f "Xvfb :99" > /dev/null; then
    error_exit "Xvfb is not running"
fi
success "Xvfb is running"

# Check 2: Playwright WebSocket server process
if ! pgrep -f "playwright run-server" > /dev/null; then
    error_exit "Playwright WebSocket Server is not running"
fi
success "Playwright WebSocket Server is running"

# Check 3: Playwright CDP server process
if ! pgrep -f "playwright launch-server" > /dev/null; then
    error_exit "Playwright CDP Server is not running"
fi
success "Playwright CDP Server is running"

# Check 4: WebSocket port listening
if ! netstat -tln 2>/dev/null | grep -q ":3000 "; then
    if ! ss -tln 2>/dev/null | grep -q ":3000 "; then
        error_exit "Port 3000 is not listening"
    fi
fi
success "WebSocket port 3000 is listening"

# Check 5: CDP port listening
if ! netstat -tln 2>/dev/null | grep -q ":9222 "; then
    if ! ss -tln 2>/dev/null | grep -q ":9222 "; then
        error_exit "Port 9222 is not listening"
    fi
fi
success "CDP port 9222 is listening"

echo -e "${GREEN}All health checks passed${NC}"
exit 0
