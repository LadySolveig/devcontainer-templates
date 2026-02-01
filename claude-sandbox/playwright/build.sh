#!/bin/bash
# @package   claude-sandbox/playwright
# @copyright Copyright (C) 2025 Martina Scholz <https://jcrafts-dev>
# @license   http://www.gnu.org/licenses/gpl-3.0.html GNU/GPL

set -euo pipefail

# Determine the script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "Building Playwright service image..."
echo ""

# Image configuration
IMAGE_NAME=git.simplysmart-it.de/simplysmart-it/claude-sandbox-playwright:latest
PLAYWRIGHT_VERSION="${PLAYWRIGHT_VERSION:-v1.55.0}"

echo "Configuration:"
echo "  Image: $IMAGE_NAME"
echo "  Playwright Version: $PLAYWRIGHT_VERSION"
echo ""

# Build the image
echo "=== Building Playwright Image ==="
docker build \
  --build-arg PLAYWRIGHT_VERSION="$PLAYWRIGHT_VERSION" \
  -t "$IMAGE_NAME" \
  "$SCRIPT_DIR" \
  --no-cache

echo ""
echo "✓ Build complete!"
echo "  Image: $IMAGE_NAME"
echo ""

# Show image size
docker images "$IMAGE_NAME" --format "  Size: {{.Size}}"
echo ""

# Prompt for push
unset USERCONFIRM
read -rp "Do you want to push the image to the registry? [y/N] " USERCONFIRM
if [[ $USERCONFIRM = "y" || $USERCONFIRM = "Y" ]]; then
    echo "Pushing $IMAGE_NAME..."
    docker push "$IMAGE_NAME"
    echo "✓ Push complete!"
else
    echo "Skipping push"
fi

echo ""
echo "Done! You can now use this image in docker-compose.yml"
