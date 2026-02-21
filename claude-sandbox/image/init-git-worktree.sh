#!/bin/bash
set -euo pipefail

echo "Checking for git worktree configuration..."

# Check if this is a regular git repo (has .git directory)
if [ -d /workspace/.git ]; then
    echo "Regular git repository detected, no worktree setup needed"
    exit 0
fi

# Check if .git file exists (indicates worktree)
if [ ! -f /workspace/.git ]; then
    echo "No git repository detected in /workspace"
    exit 0
fi

# Verify this is a worktree
if ! grep -q "gitdir:" /workspace/.git; then
    echo "WARNING: .git exists but is not a valid worktree pointer"
    exit 1
fi

echo "Git worktree detected, configuring read-only access via environment variables..."

# Check if main .git directory was mounted
if [ ! -d /workspace-git-main ]; then
    echo "ERROR: Main git directory not mounted at /workspace-git-main"
    echo "The initializeCommand may have failed. Check .devcontainer/git-main on host."
    exit 1
fi

# Verify it's actually a git directory
if [ ! -d /workspace-git-main/worktrees ]; then
    echo "ERROR: /workspace-git-main doesn't appear to be a valid git directory"
    echo "Missing worktrees/ subdirectory"
    exit 1
fi

# Extract worktree name from current gitdir path
GITDIR=$(grep "gitdir:" /workspace/.git | cut -d' ' -f2)
WORKTREE_NAME=$(basename "$GITDIR")

echo "Worktree name: $WORKTREE_NAME"

# Set git environment variables for this worktree
GIT_DIR_PATH="/workspace-git-main/worktrees/$WORKTREE_NAME"

if [ ! -d "$GIT_DIR_PATH" ]; then
    echo "ERROR: Worktree metadata not found at: $GIT_DIR_PATH"
    echo "Available worktrees:"
    ls -la /workspace-git-main/worktrees/ || echo "  (none found)"
    exit 1
fi

# Write environment variables to a file that will be sourced by shell
cat > /home/node/.git-worktree-env << EOF
# Git worktree environment variables (auto-generated)
# This file is sourced by .zshrc to enable read-only git access in devcontainer
export GIT_DIR="$GIT_DIR_PATH"
export GIT_WORK_TREE="/workspace"
export GIT_COMMON_DIR="/workspace-git-main"
EOF

chown node:node /home/node/.git-worktree-env

echo "Git worktree configuration complete"
echo "Created /home/node/.git-worktree-env with:"
echo "  GIT_DIR=$GIT_DIR_PATH"
echo "  GIT_WORK_TREE=/workspace"
echo "  GIT_COMMON_DIR=/workspace-git-main"
echo ""
echo "⚠️  Container has READ-ONLY git access"
echo "   - Can view history, status, diffs"
echo "   - Cannot commit, push, or modify repository"
echo "   - Use host environment for write operations"

# Source the env file to make it available in this script
source /home/node/.git-worktree-env

# Verify git works (read-only)
if ! git status >/dev/null 2>&1; then
    echo "WARNING: git status failed after worktree setup"
    echo "Attempting to diagnose..."
    echo "GIT_DIR=$GIT_DIR"
    echo "GIT_COMMON_DIR=$GIT_COMMON_DIR"
    ls -la "$GIT_DIR" || echo "GIT_DIR not found"
    ls -la "$GIT_COMMON_DIR" || echo "GIT_COMMON_DIR not found"
    exit 1
fi

echo "Git worktree verification passed ✓ (read-only access)"
git branch --show-current || echo "(detached HEAD)"
