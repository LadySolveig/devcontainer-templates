#!/bin/bash
# @package   jcrafts-claude-sandbox/fetch
# @copyright Copyright (C) 2025 Martina Scholz <https://jcrafts-dev>
# @license   http://www.gnu.org/licenses/gpl-3.0.html GNU/GPL

set -euo pipefail  # Exit on error, undefined vars, and pipeline failures

LOCAL_NAME=git.simplysmart-it.de/simplysmart-it/claude-sandbox-fetch:latest

echo "Building $LOCAL_NAME"
BUILD_PATH=${BUILD:-.}

docker build \
-t $LOCAL_NAME $BUILD_PATH --no-cache #--progress=plain # --> for debugging

# Pull the image ?
unset USERCONFIRM
read -rp "Do you want to push the image? [y/N] " USERCONFIRM
if [[ $USERCONFIRM = "y" || $USERCONFIRM = "Y" ]]; then
    docker push $LOCAL_NAME
fi
