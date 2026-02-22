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

# ── Fetch asset URL and SHA256 checksum ──────────────────────────────────────
# Outputs two lines: <download_url> and <sha256_hex>.
# The SHA256 is parsed from the release body markdown table where Joomla
# publishes it alongside each asset, e.g.:
#   | [ZIP Archive (.zip)](…/Joomla_X.Y.Z-Stable-Full_Package.zip) | `<64-hex>` |
log "Fetching release info for tag $TAG…"
mapfile -t FETCH_OUTPUT < <(python3 - "$TAG" <<'PYEOF'
import sys, json, re, urllib.request, urllib.error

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

# Find the Full_Package.zip asset
asset_url = None
asset_name = None
for asset in release.get("assets", []):
    name = asset.get("name", "")
    if name.endswith("-Full_Package.zip"):
        asset_url = asset["browser_download_url"]
        asset_name = name
        break

if not asset_url:
    print(f"ERROR: No *-Full_Package.zip asset found for tag '{tag}'.", file=sys.stderr)
    sys.exit(1)

# Extract SHA256 from the release body markdown table.
# Pattern: asset filename appears in a link URL, followed by | `<64-hex>` |
body = release.get("body", "")
pattern = re.escape(asset_name) + r'[^\n|]*\|\s*`([a-f0-9]{64})`'
m = re.search(pattern, body)
if m:
    print(asset_url)
    print(m.group(1))
else:
    print(asset_url)   # hash line intentionally omitted
sys.exit(0)
PYEOF
)

ASSET_URL="${FETCH_OUTPUT[0]}"
EXPECTED_SHA256="${FETCH_OUTPUT[1]:-}"   # empty when not found in release body

log "Download URL: $ASSET_URL"
[ -n "$EXPECTED_SHA256" ] && log "Expected SHA256: $EXPECTED_SHA256"

# ── Download ─────────────────────────────────────────────────────────────────
TMPZIP=$(mktemp /tmp/joomla-XXXXXX.zip)
trap 'rm -f "$TMPZIP"' EXIT

log "Downloading Joomla $TAG…"
curl -fsSL --retry 3 --retry-delay 5 -o "$TMPZIP" "$ASSET_URL"

# ── Verify checksum ───────────────────────────────────────────────────────────
if [ -n "$EXPECTED_SHA256" ]; then
    log "Verifying SHA256 checksum…"
    echo "$EXPECTED_SHA256  $TMPZIP" | sha256sum -c --quiet || {
        log "ERROR: SHA256 verification failed – aborting installation."
        exit 1
    }
    log "SHA256 verified."
else
    log "WARNING: No SHA256 checksum published for this release (expected for Joomla 4.x and older). Skipping verification."
fi

# ── Extract ───────────────────────────────────────────────────────────────────
log "Extracting to $WEBROOT…"
unzip -q "$TMPZIP" -d "$WEBROOT"

log "Joomla $TAG downloaded successfully in $WEBROOT."
