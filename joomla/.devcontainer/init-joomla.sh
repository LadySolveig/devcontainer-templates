#!/bin/bash
# init-joomla.sh – Auto-install Joomla into /var/www/html at container startup.
#
# Controlled by the JOOMLA_VERSION env var:
#   (empty) or "latest" → newest stable (non-prerelease, non-draft) release
#   "5" or "6"          → latest stable in that major series
#   "5.4.3", "6.1.0-beta1", etc. → exact GitHub tag
#
# The script is a no-op when /var/www/html is non-empty.

set -euo pipefail

WEBROOT="/var/www/html"
LOG_PREFIX="[init-joomla]"
GITHUB_API="https://api.github.com/repos/joomla/joomla-cms/releases"

log() { echo "$LOG_PREFIX $*"; }

# ── Skip if webroot already has content ──────────────────────────────────────
if [ -n "$(ls -A "$WEBROOT" 2>/dev/null)" ]; then
    log "Webroot is non-empty – skipping Joomla installation."
    exit 0
fi

# ── Resolve version ──────────────────────────────────────────────────────────
VERSION="${JOOMLA_VERSION:-}"

resolve_latest_stable() {
    local major_filter="${1:-}"
    python3 - "$major_filter" <<'PYEOF'
import sys, json, urllib.request, urllib.error

major_filter = sys.argv[1]  # e.g. "5", "6", or "" for any

url = "https://api.github.com/repos/joomla/joomla-cms/releases?per_page=50"
req = urllib.request.Request(url, headers={"User-Agent": "init-joomla-sh"})
try:
    with urllib.request.urlopen(req, timeout=30) as resp:
        releases = json.load(resp)
except urllib.error.URLError as e:
    print(f"ERROR: GitHub API request failed: {e}", file=sys.stderr)
    sys.exit(1)

for rel in releases:
    if rel.get("draft") or rel.get("prerelease"):
        continue
    tag = rel.get("tag_name", "")
    if major_filter and not tag.startswith(major_filter + "."):
        continue
    print(tag)
    sys.exit(0)

print(f"ERROR: No stable release found{' for major ' + major_filter if major_filter else ''}.", file=sys.stderr)
sys.exit(1)
PYEOF
}

if [ -z "$VERSION" ] || [ "$VERSION" = "latest" ]; then
    log "Resolving latest stable Joomla release…"
    TAG=$(resolve_latest_stable "")
    log "Auto-selected latest stable: $TAG"
elif echo "$VERSION" | grep -qE '^[0-9]+$'; then
    log "Resolving latest stable Joomla $VERSION.x release…"
    TAG=$(resolve_latest_stable "$VERSION")
    log "Auto-selected latest $VERSION.x stable: $TAG"
else
    TAG="$VERSION"
    log "Using exact tag: $TAG"
fi

# ── Fetch asset URL for the full package zip ─────────────────────────────────
log "Fetching release info for tag $TAG…"
ASSET_URL=$(python3 - "$TAG" <<'PYEOF'
import sys, json, urllib.request, urllib.error

tag = sys.argv[1]
url = f"https://api.github.com/repos/joomla/joomla-cms/releases/tags/{tag}"
req = urllib.request.Request(url, headers={"User-Agent": "init-joomla-sh"})
try:
    with urllib.request.urlopen(req, timeout=30) as resp:
        release = json.load(resp)
except urllib.error.HTTPError as e:
    if e.code == 404:
        print(f"ERROR: Release tag '{tag}' not found on GitHub.", file=sys.stderr)
    else:
        print(f"ERROR: GitHub API error {e.code}: {e.reason}", file=sys.stderr)
    sys.exit(1)
except urllib.error.URLError as e:
    print(f"ERROR: GitHub API request failed: {e}", file=sys.stderr)
    sys.exit(1)

for asset in release.get("assets", []):
    name = asset.get("name", "")
    if name.endswith("-Full_Package.zip"):
        print(asset["browser_download_url"])
        sys.exit(0)

print(f"ERROR: No *-Full_Package.zip asset found for tag '{tag}'.", file=sys.stderr)
sys.exit(1)
PYEOF
)

log "Download URL: $ASSET_URL"

# ── Download and extract ─────────────────────────────────────────────────────
TMPZIP=$(mktemp /tmp/joomla-XXXXXX.zip)
trap 'rm -f "$TMPZIP"' EXIT

log "Downloading Joomla $TAG…"
curl -fsSL --retry 3 --retry-delay 5 -o "$TMPZIP" "$ASSET_URL"

log "Extracting to $WEBROOT…"
unzip -q "$TMPZIP" -d "$WEBROOT"

log "Joomla $TAG installed successfully in $WEBROOT."
