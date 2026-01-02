#!/bin/bash
# @package   jcrafts-claude-sandbox/imgage
# @copyright Copyright (C) 2025 Martina Scholz <https://jcrafts-dev>
# @license   http://www.gnu.org/licenses/gpl-3.0.html GNU/GPL

set -euo pipefail  # Exit on error, undefined vars, and pipeline failures

LOCAL_NAME=git.simplysmart-it.de/simplysmart-it/claude-sandbox-devcontainer:latest
    
echo "Building $LOCAL_NAME"
BUILD_PATH=${BUILD:-.}

docker build \
--build-arg TZ="${TZ:-Europe/Berlin}" \
--build-arg CLAUDE_CODE_VERSION="latest" \
--build-arg GIT_DELTA_VERSION="0.18.2" \
--build-arg ZSH_IN_DOCKER_VERSION="1.2.0" \
-t $LOCAL_NAME $BUILD_PATH --no-cache #--progress=plain # --> for debugging

# Pull the image ?
unset USERCONFIRM
read -rp "Do you want to pull the image? [y/N] " USERCONFIRM
if [[ $USERCONFIRM = "y" || $USERCONFIRM = "Y" ]]; then
    docker push $LOCAL_NAME
fi
