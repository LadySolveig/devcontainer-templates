#!/bin/bash
set -e

echo "Starting Playwright Browser Server..."

# Clean up any stale X11 lock files
rm -f /tmp/.X99-lock

# Start Xvfb (X virtual framebuffer)
echo "Starting Xvfb..."
Xvfb :99 -screen 0 1920x1080x24 -nolisten tcp -nolisten unix &
XVFB_PID=$!
echo "Xvfb started with PID $XVFB_PID"

# Wait for Xvfb to initialize
sleep 3

# Verify Xvfb is running
if ! ps -p $XVFB_PID > /dev/null; then
    echo "ERROR: Xvfb failed to start"
    exit 1
fi

# Start Chromium with CDP endpoint
echo "Starting Chromium with CDP endpoint..."
cd /app

# Get Chromium path from Playwright
CHROMIUM_PATH=$(npx playwright install --dry-run chromium 2>&1 | grep -o '/ms-playwright/chromium-[0-9]*/chrome-linux/chrome' | head -1)

if [ -z "$CHROMIUM_PATH" ]; then
    # Fallback: find chromium executable
    CHROMIUM_PATH=$(find /ms-playwright -name chrome -type f 2>/dev/null | head -1)
fi

if [ -z "$CHROMIUM_PATH" ]; then
    echo "ERROR: Could not find Chromium executable"
    exit 1
fi

echo "Using Chromium at: $CHROMIUM_PATH"

# Launch Chromium with remote debugging on localhost:9223 (internal port)
echo "Starting Chromium CDP on localhost:9223..."
"$CHROMIUM_PATH" \
  --remote-debugging-port=9223 \
  --no-sandbox \
  --disable-gpu \
  --disable-dev-shm-usage \
  --disable-software-rasterizer \
  --disable-extensions \
  --disable-background-networking \
  --disable-background-timer-throttling \
  --disable-backgrounding-occluded-windows \
  --disable-renderer-backgrounding \
  --disable-features=TranslateUI,MediaRouter \
  --disable-ipc-flooding-protection \
  --enable-features=NetworkService,NetworkServiceInProcess \
  --headless=new \
  --hide-scrollbars \
  --mute-audio \
  --disable-breakpad \
  --no-first-run \
  --no-default-browser-check \
  --disable-sync \
  --disable-cloud-import \
  --disable-component-update \
  --bwsi \
  --user-data-dir=/tmp/chrome-userdata \
  about:blank > /dev/null 2>&1 &

CDP_PID=$!
echo "Chromium started with PID $CDP_PID"

# Wait for Chromium CDP to be ready
sleep 3

# Start HTTP proxy to forward 0.0.0.0:9222 -> 127.0.0.1:9223 with proper Host header
echo "Starting CDP HTTP proxy: 0.0.0.0:9222 -> 127.0.0.1:9223..."
node /app/cdp-proxy.js &
PROXY_PID=$!
echo "CDP proxy started with PID $PROXY_PID"

# Wait for proxy to initialize
sleep 2

# Wait for services to be ready
sleep 2

# Verify Chromium is running
if ! ps -p $CDP_PID > /dev/null; then
    echo "ERROR: Chromium failed to start"
    kill $XVFB_PID 2>/dev/null || true
    kill $PROXY_PID 2>/dev/null || true
    exit 1
fi

# Verify proxy is running
if ! ps -p $PROXY_PID > /dev/null; then
    echo "ERROR: CDP proxy failed to start"
    kill $CDP_PID 2>/dev/null || true
    kill $XVFB_PID 2>/dev/null || true
    exit 1
fi

echo "==================================="
echo "Chromium CDP Server is ready!"
echo "Display: :99"
echo "CDP endpoint: http://0.0.0.0:9222"
echo "Xvfb PID: $XVFB_PID"
echo "Chromium PID: $CDP_PID"
echo "Proxy PID: $PROXY_PID"
echo "==================================="

# Trap signals for graceful shutdown
shutdown() {
    echo "Shutting down Chromium CDP Server..."

    echo "Stopping CDP proxy (PID $PROXY_PID)..."
    kill -TERM $PROXY_PID 2>/dev/null || true
    wait $PROXY_PID 2>/dev/null || true

    echo "Stopping Chromium (PID $CDP_PID)..."
    kill -TERM $CDP_PID 2>/dev/null || true
    wait $CDP_PID 2>/dev/null || true

    echo "Stopping Xvfb (PID $XVFB_PID)..."
    kill -TERM $XVFB_PID 2>/dev/null || true
    wait $XVFB_PID 2>/dev/null || true

    echo "Shutdown complete"
    exit 0
}

trap shutdown SIGTERM SIGINT

# Wait for the CDP server process to exit
wait $CDP_PID

# If we reach here, the process exited
echo "ERROR: CDP server exited unexpectedly"
shutdown
