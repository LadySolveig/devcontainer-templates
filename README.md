# Devcontainer Templates and Images

This repository contains a collection of development container (devcontainer) templates and Docker images designed to streamline the setup of development environments for various projects. Each template is tailored to specific use cases, providing pre-configured settings and dependencies to enhance productivity.

## Table of Contents

- [Available Templates](#available-templates)
- [Architecture](#architecture)
- [Building Docker Images](#building-docker-images)
- [Enabling/Disabling Playwright Service](#enablingdisabling-playwright-service)
- [Using Playwright with Claude Code](#using-playwright-with-claude-code)
- [Resource Limits](#resource-limits)
- [Using Fetch Service (Optional)](#using-fetch-service-optional)
- [Using llama.cpp Service (Optional)](#using-llamacpp-service-optional)
- [Git Worktree Support](#git-worktree-support)
- [Configuration](#configuration)
- [Volumes](#volumes)
- [Troubleshooting](#troubleshooting-1)
- [Security Considerations](#security-considerations-1)
- [Joomla Devcontainer](#joomla-devcontainer)
  - [Services](#services)
  - [URLs](#urls)
  - [Setup](#setup)
  - [Xdebug](#xdebug)
  - [Source Code](#source-code)
  - [Trusting Caddy's Root CA on the Host System](#trusting-caddys-root-ca-on-the-host-system)
- [Further Documentation](#further-documentation)

## Available Templates
- **Claude Sandbox**: A devcontainer template for setting up a sandbox environment for Claude, an AI assistant. This template includes configurations for terminal profiles and essential development tools.
- **Joomla**: A devcontainer template for Joomla / PHP development with MySQL, phpMyAdmin, Maildev, and a Caddy HTTPS reverse proxy for `.test` domains.

## Architecture

The Claude Sandbox uses a **multi-container Docker Compose setup** with four services:

- **workspace**: Main development environment with Claude CLI, Node.js 22, and strict firewall security
- **playwright** (optional): MCP-based browser automation service for web testing, screenshots, and page analysis
- **fetch** (optional): MCP-based HTTP fetch service that gives Claude unrestricted web access for research
- **llama.cpp** (optional): Local LLM inference server with Vulkan GPU acceleration for running quantized language models

### Multi-Container Benefits
- **Official MCP Integration**: Uses Microsoft's official Playwright MCP server for native Claude Code integration
- **Optional services**: Enable/disable Playwright, fetch, and llama.cpp based on your needs
- **Resource isolation**: Services run in separate containers with defined limits (2GB RAM, 2 CPU for Playwright; 512MB for fetch)
- **Network security**: Playwright and fetch containers have no outbound firewall (for external access), while workspace remains locked down; fetch has SSRF protection blocking internal Docker services
- **Test local and external**: Can test both your local dev servers (`http://workspace:3000`) and external websites
- **Web research**: Claude can fetch and read arbitrary URLs via the fetch MCP tool
- **Local AI inference**: Run your own LLM models locally with GPU acceleration via llama.cpp
- **Independent updates**: Update workspace, Playwright, fetch, and llama.cpp images separately

## Building Docker Images

This repository uses **pre-built Docker images** for both services. Build them before using the devcontainer.

### What's Included

**Workspace Image:**
- Node.js 22 LTS (supported until April 2027)
- Claude Code CLI (native installation method)
- Git, development tools, and utilities
- Strict iptables firewall (whitelists GitHub, npm, Anthropic APIs)
- Pre-configured Playwright MCP server (`@playwright/mcp`)
- Default Claude agents (code-reviewer, debugger, joomla-php-expert)
- PHP 8.5 (via Sury repository, with common extensions: mbstring, xml, curl, zip, bcmath, intl, gd, mysql, pgsql, sqlite3, ldap)
- Git worktree support (`init-git-worktree.sh`)
- Zsh with Powerline10k theme

**Playwright Image:**
- Official Microsoft Playwright base image (v1.55.0)
- Pre-installed browsers: Chromium, Firefox, Webkit
- Xvfb for headless display rendering
- Chromium CDP (Chrome DevTools Protocol) endpoint with HTTP proxy
- Resource-limited for stability (2GB RAM, 2 CPU)

**Fetch Image:**
- Node 24 Alpine base
- `mcp-server-fetch` (Python) for fetching URLs and returning markdown content
- `supergateway` bridges the stdio MCP server to SSE over HTTP (port 8808)
- SSRF firewall (blocks RFC1918/loopback/link-local outbound)
- Resource-limited (512MB RAM, 1 CPU)

### Build Workspace Image
```bash
cd claude-sandbox/image
./build.sh
```

**Available build arguments:**
- `TZ`: Timezone (default: `Europe/Berlin`)
- `CLAUDE_CODE_VERSION`: Claude Code version (default: `latest`)
- `GIT_DELTA_VERSION`: Git Delta version (default: `0.18.2`)
- `ZSH_IN_DOCKER_VERSION`: Zsh theme version (default: `1.2.1`)

You can customize by setting environment variables before building:
```bash
export TZ=America/New_York
export CLAUDE_CODE_VERSION=1.2.3
./build.sh
```

### Build Playwright Image
```bash
cd claude-sandbox/playwright
./build.sh
```

**Available build arguments:**
- `PLAYWRIGHT_VERSION`: Playwright base image version (default: `v1.55.0`)

You can customize by setting environment variables:
```bash
export PLAYWRIGHT_VERSION=v1.56.0
./build.sh
```

**Note:** The Playwright base image (~2.5GB) includes all browsers. First build may take several minutes.

### Build Fetch Image
```bash
cd claude-sandbox/fetch
./build.sh
```

### Build All Images
You can build all images sequentially:
```bash
cd claude-sandbox/image && ./build.sh
cd ../playwright && ./build.sh
cd ../fetch && ./build.sh
```

## Enabling/Disabling Playwright Service

The Playwright service is **disabled by default**. To enable it:

1. Edit `.devcontainer/devcontainer.json` and add `"playwright"` to `runServices`:
   ```json
   "runServices": ["workspace", "playwright"]
   ```

2. Rebuild your devcontainer in VS Code

3. Verify Playwright is running:
   ```bash
   docker ps  # Should show both workspace and playwright containers
   ```

4. Claude Code will automatically detect and use the Playwright MCP server

To disable Playwright, remove `"playwright"` from `runServices`:
```json
"runServices": ["workspace"]
```

## Using Playwright with Claude Code

When enabled, Playwright is accessible through the **official Playwright MCP server**, which provides native integration with Claude Code.

### What is MCP?

MCP (Model Context Protocol) is an open standard by Anthropic that enables AI models to interact with external tools. The Playwright MCP server connects Claude Code to the Playwright browser server running in the separate container.

### Architecture

```
┌─────────────────────────────────┐       ┌──────────────────────────────┐
│  Workspace Container            │       │  Playwright Container        │
│                                 │       │                              │
│  - Claude Code                  │       │  - Chromium CDP Server       │
│  - @playwright/mcp (MCP server) │──────►│  - CDP HTTP Proxy            │
│  - Your dev server :3000        │       │  - Xvfb (headless display)   │
│  - Strict firewall              │       │  - 2GB RAM, 2 CPU limits     │
│                                 │       │  - No firewall               │
└─────────────────────────────────┘       └──────────────────────────────┘
         http://playwright:9222 (CDP Endpoint)
```

### Using Playwright with Claude

Once enabled, simply ask Claude Code to interact with web pages:

**Example Prompts:**

```
"Use Playwright to visit https://example.com and take a screenshot"

"Navigate to https://github.com and get the page title"

"Open my local dev server at http://workspace:3000 and test the login form"

"Visit https://example.com and analyze the accessibility of the page"

"Take a PDF of the current page"
```

Claude Code will automatically use the Playwright MCP server to:
- ✅ Open browsers (Chromium, Firefox, or Webkit)
- ✅ Navigate to URLs (external sites or local dev servers)
- ✅ Take screenshots and PDFs
- ✅ Execute JavaScript
- ✅ Analyze page structure and accessibility
- ✅ Interact with page elements

### Testing Local Development

You can test your local development server running in the workspace:

```bash
# In workspace: Start your dev server
npm run dev  # Runs on http://localhost:3000

# Ask Claude:
"Use Playwright to visit http://workspace:3000 and test the homepage"
```

The Playwright container can access your workspace server via Docker network at `http://workspace:<port>`.

### MCP Configuration

The MCP server is **pre-configured in the workspace image** at `/home/node/.claude/.mcp.json`:

```json
{
  "mcpServers": {
    "playwright": {
      "command": "npx",
      "args": ["@playwright/mcp", "--cdp-endpoint", "http://playwright:9222"]
    }
  }
}
```

This configuration is baked into the Docker image (just like the default agents), so Playwright MCP is automatically available when you enable the Playwright service. No manual setup required!

### Manual Usage (Advanced)

If you need to use Playwright programmatically (without Claude), you can connect to the browser server:

**JavaScript/Node.js:**
```javascript
const { chromium } = require('playwright');

// Connect via CDP endpoint
const browser = await chromium.connectOverCDP('http://playwright:9222');
const page = await browser.newPage();
await page.goto('https://example.com');
await page.screenshot({ path: 'screenshot.png' });
await browser.close();
```

**Python:**
```python
from playwright.sync_api import sync_playwright

with sync_playwright() as p:
    # Connect via CDP endpoint
    browser = p.chromium.connect_over_cdp('http://playwright:9222')
    page = browser.new_page()
    page.goto('https://example.com')
    page.screenshot(path='screenshot.png')
    browser.close()
```

Note: You'll need to install the Playwright library in your workspace if using programmatically (`npm install playwright` or `pip install playwright`).

### Screenshots and Artifacts

When Claude takes screenshots or generates PDFs, they are saved in your workspace directory (accessible from both containers via the shared volume mount).

## Resource Limits

The Playwright service has defined resource limits for stability:
- **CPU**: 2 cores maximum
- **Memory**: 2GB maximum
- **Shared Memory**: 2GB (required for Chromium rendering)

## Using Fetch Service (Optional)

The fetch service gives Claude the ability to **fetch and read arbitrary URLs** via the MCP `fetch` tool. The workspace container's firewall blocks all outbound HTTP, so this sidecar provides an escape hatch for web research while keeping the workspace itself locked down.

### Architecture

```
┌─────────────────────────────────┐       ┌──────────────────────────────┐
│  Workspace Container            │       │  Fetch Container             │
│                                 │       │                              │
│  - Claude Code                  │       │  - mcp-server-fetch (Python) │
│  - fetch MCP client (SSE)       │──────►│  - supergateway (SSE bridge) │
│  - Strict firewall              │       │  - SSRF blocklist (iptables) │
│                                 │       │  - 512MB RAM, 1 CPU limit    │
└─────────────────────────────────┘       └──────────────────────────────┘
         http://fetch:8808/sse (MCP SSE endpoint)
```

### Enabling/Disabling Fetch Service

The fetch service is **disabled by default**. To enable it:

1. Edit `.devcontainer/devcontainer.json` and add `"fetch"` to `runServices`:
   ```json
   "runServices": ["workspace", "fetch"]
   ```

2. Rebuild your devcontainer in VS Code

3. Claude Code will automatically detect and use the fetch MCP tool

To disable, remove `"fetch"` from `runServices`:
```json
"runServices": ["workspace"]
```

### Using Fetch with Claude

Once enabled, simply ask Claude to fetch URLs:

```
"Fetch https://example.com and summarize the content"

"Read the documentation at https://docs.example.com/api and explain the endpoints"

"Fetch this page and extract all the code examples: https://..."
```

Claude Code will automatically use the `fetch` MCP tool to retrieve web content and return it as markdown.

### Security Properties

- ✅ Workspace firewall is **untouched** — no new holes in the workspace container
- ✅ Port 8808 not exposed to host (internal Docker network only, via `expose`)
- ✅ Service is opt-in (disabled by default)
- ✅ **SSRF protection**: RFC1918, loopback, and link-local ranges are blocked via iptables inside the fetch container — Claude cannot use the fetch tool to reach internal Docker services (`workspace`, `playwright`, `llama.cpp`) even if instructed to
- ✅ Docker DNS (`127.0.0.11:53`) is explicitly allowed so hostname resolution works
- ⚠️ The fetch container has unrestricted access to public internet (same as playwright)

## Using llama.cpp Service (Optional)

The llama.cpp service provides a **local LLM inference server** with GPU acceleration, allowing you to run quantized language models on your own hardware.

### What is llama.cpp?

llama.cpp is a high-performance inference engine for large language models written in C++. It supports:
- Quantized model formats (GGUF) for reduced memory usage
- GPU acceleration via Vulkan (AMD/Intel) or CUDA (NVIDIA)
- OpenAI-compatible API endpoints
- Multiple model architectures (Llama, Mistral, Qwen, etc.)

### Architecture

```
┌─────────────────────────────────┐       ┌──────────────────────────────┐
│  Workspace Container            │       │  llama.cpp Container         │
│                                 │       │                              │
│  - Claude Code                  │       │  - llama.cpp server          │
│  - Your applications            │──────►│  - Vulkan GPU acceleration   │
│  - Strict firewall              │       │  - Quantized LLM models      │
│                                 │       │  - OpenAI-compatible API     │
└─────────────────────────────────┘       └──────────────────────────────┘
         http://llama.cpp:8080 (REST API)
```

### Prerequisites

Before enabling llama.cpp, ensure:

1. **Docker image exists**: Build or pull the `llama.cpp:server-vulkan-local` image
2. **Model file exists**: Place your GGUF model at `~/scripts/llama/models/` on the host
3. **GPU drivers**: AMD Vulkan drivers installed on the host system
4. **GPU device access**: `/dev/dri` device available

### Enabling/Disabling llama.cpp Service

The llama.cpp service is **disabled by default**. To enable it:

1. Edit `.devcontainer/devcontainer.json` and add `"llama.cpp"` to `runServices`:
   ```json
   "runServices": ["workspace", "llama.cpp"]
   ```

2. Update the model path and configuration in `.devcontainer/docker-compose.yml`:
   ```yaml
   llama.cpp:
     environment:
       - LLAMA_ARG_MODEL=/models/your-model-name.gguf
     volumes:
       - /path/to/your/models:/models
   ```

3. Rebuild your devcontainer in VS Code

4. Verify llama.cpp is running:
   ```bash
   docker ps  # Should show llama.cpp container
   curl http://llama.cpp:8080/health  # Should return 200 OK
   ```

To disable llama.cpp, remove `"llama.cpp"` from `runServices`:
```json
"runServices": ["workspace"]
```

### Current Configuration

The llama.cpp service in this setup is configured with:

- **Model**: `Qwen3-Coder-30B-A3B-Instruct-Q4_K_M.gguf` (coding-focused model)
- **GPU Backend**: Vulkan (AMD)
- **GPU Layers**: 999 (offload all layers to GPU)
- **Context Size**: 32768 tokens
- **API Port**: 8080 (internal only, not exposed to host)
- **Model Path**: `~/scripts/llama/models` (host directory mounted to container)

### Usage from Workspace

Once enabled, you can interact with the LLM server from your workspace:

**Test the API:**
```bash
# Health check
curl http://llama.cpp:8080/health

# Get model info
curl http://llama.cpp:8080/v1/models
```

**Text completion:**
```bash
curl http://llama.cpp:8080/v1/completions \
  -H "Content-Type: application/json" \
  -d '{
    "prompt": "Once upon a time",
    "max_tokens": 100,
    "temperature": 0.7
  }'
```

**Chat completion (OpenAI-compatible):**
```bash
curl http://llama.cpp:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
  -d '{
    "messages": [
      {"role": "system", "content": "You are a helpful assistant."},
      {"role": "user", "content": "What is Docker?"}
    ],
    "max_tokens": 200
  }'
```

### Programmatic Usage

**Node.js/JavaScript:**
```javascript
const response = await fetch('http://llama.cpp:8080/v1/chat/completions', {
  method: 'POST',
  headers: { 'Content-Type': 'application/json' },
  body: JSON.stringify({
    messages: [
      { role: 'system', content: 'You are a helpful coding assistant.' },
      { role: 'user', content: 'Explain async/await in JavaScript' }
    ],
    max_tokens: 300,
    temperature: 0.7
  })
});
const data = await response.json();
console.log(data.choices[0].message.content);
```

**Python:**
```python
import requests

response = requests.post(
    'http://llama.cpp:8080/v1/chat/completions',
    json={
        'messages': [
            {'role': 'system', 'content': 'You are a helpful coding assistant.'},
            {'role': 'user', 'content': 'Explain list comprehensions in Python'}
        ],
        'max_tokens': 300,
        'temperature': 0.7
    }
)
print(response.json()['choices'][0]['message']['content'])
```

**Using OpenAI SDK (drop-in replacement):**
```python
from openai import OpenAI

# Point to local llama.cpp server
client = OpenAI(
    base_url="http://llama.cpp:8080/v1",
    api_key="not-needed"  # llama.cpp doesn't require API key
)

response = client.chat.completions.create(
    model="local-model",  # Model name is ignored by llama.cpp
    messages=[
        {"role": "system", "content": "You are a helpful assistant."},
        {"role": "user", "content": "Write a Python function to calculate fibonacci"}
    ]
)
print(response.choices[0].message.content)
```

### Use Cases

- **Privacy-focused AI**: Run LLMs locally without sending data to external APIs
- **Cost reduction**: No API fees for inference
- **Offline development**: Work with LLMs without internet connectivity
- **Experimentation**: Test different models and configurations
- **Low-latency inference**: Direct network access within Docker Compose
- **Custom fine-tuned models**: Run your own trained models

### GPU Configuration

The service uses **Vulkan** for GPU acceleration (AMD GPUs):

```yaml
environment:
  - LLAMA_ARG_N_GPU_LAYERS=999  # Offload all layers to GPU
  - VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/radeon_icd.json  # AMD GPU
  - LD_LIBRARY_PATH=/usr/lib64:${LD_LIBRARY_PATH:-}
devices:
  - /dev/dri:/dev/dri  # GPU device passthrough
```

**For NVIDIA GPUs**, you would need to:
1. Use a CUDA-enabled llama.cpp image
2. Replace `devices` with `runtime: nvidia`
3. Remove Vulkan-specific environment variables

### Performance Considerations

- **Quantization**: Q6_K_L offers good balance between quality and performance
- **GPU layers**: Set to 999 to offload all layers (requires sufficient VRAM)
- **Context size**: Default is usually 2048-4096 tokens, configurable via `LLAMA_ARG_CTX_SIZE`
- **Batch size**: Affects throughput, configurable via `LLAMA_ARG_BATCH_SIZE`

### Troubleshooting

**Container not starting:**
```bash
# Check logs
docker logs <llama-cpp-container-id>

# Common issues:
# - Model file not found (check volume mount path)
# - GPU device not accessible (check /dev/dri permissions)
# - Insufficient VRAM for the model
```

**API not responding:**
```bash
# Verify container is running
docker ps | grep llama.cpp

# Test connection from workspace
curl -v http://llama.cpp:8080/health

# Check if port is exposed internally
docker exec <workspace-container> ping llama.cpp
```

**Poor performance:**
- Increase GPU layers if you have VRAM available
- Use smaller quantization (Q4_K_M instead of Q6_K_L)
- Check GPU utilization: `watch -n 1 cat /sys/class/drm/card0/device/gpu_busy_percent`

### Security Considerations

**llama.cpp Container:**
- ✅ Port 8080 not exposed to host (internal Docker network only)
- ✅ Network isolated from external access
- ✅ GPU device access limited to `/dev/dri`
- ✅ No internet access required once model is downloaded
- ⚠️ Host directory mounted for models (read-only recommended)

**Recommendation:** Only enable when needed for AI inference tasks. The service consumes GPU resources even when idle.

## Git Worktree Support

The workspace image includes built-in support for Git worktrees. When the `/workspace` directory is a git worktree (i.e., contains a `.git` file rather than a `.git` directory), the `init-git-worktree.sh` script automatically configures the environment.

### How It Works

On container start, the script detects a worktree setup and sets the following environment variables (sourced automatically via `.zshrc`):

```bash
GIT_DIR=/workspace-git-main/worktrees/<worktree-name>
GIT_WORK_TREE=/workspace
GIT_COMMON_DIR=/workspace-git-main
```

This gives the container **read-only git access** — you can view history, status, and diffs, but commits and pushes must be made from the host environment.

### Requirements

- Mount the main `.git` directory of the parent repository at `/workspace-git-main` in your `docker-compose.yml`
- The `init-git-worktree.sh` script is run with sudo privileges (configured via sudoers)

### Limitations

- ⚠️ Container has read-only git access by design
- Write operations (commit, push, branch creation) must be performed on the host

## Configuration

### Service Selection (.devcontainer/devcontainer.json)

Control which services start by editing the `runServices` array:

```json
{
  "runServices": ["workspace"]  // All optional services disabled
}
```

To enable Playwright:
```json
{
  "runServices": ["workspace", "playwright"]
}
```

To enable fetch:
```json
{
  "runServices": ["workspace", "fetch"]
}
```

To enable llama.cpp:
```json
{
  "runServices": ["workspace", "llama.cpp"]
}
```

To enable all optional services:
```json
{
  "runServices": ["workspace", "playwright", "fetch", "llama.cpp"]
}
```

## Volumes

The setup uses Docker named volumes for persistence:

**Workspace volumes:**
- `claude-code-bashhistory`: Bash command history (persistent across rebuilds)
- `claude-code-config`: Claude CLI configuration, MCP settings, and agents (persistent across rebuilds). Managed config files (`agents/*.md`, `mcp.json`, `CLAUDE.md`) are automatically synced from the image on every container start — only newer files overwrite existing ones (`cp -u`), so user edits are preserved until the next image rebuild. No need to delete the volume to pick up config changes.

**Playwright volumes:**
- `playwright_browsers`: Pre-installed Playwright browsers (~2GB) - Chromium, Firefox, Webkit (persistent across rebuilds)

**Shared workspace:**
- Your project files at `/workspace` are bind-mounted and accessible from both containers

## Troubleshooting

### Playwright Service Not Starting
```bash
# Check if Playwright is in runServices
cat .devcontainer/devcontainer.json | grep runServices

# Check container status
docker ps

# View Playwright logs
docker logs <playwright-container-id>
```

### MCP Server Not Detected
```bash
# Verify MCP configuration exists
cat /home/node/.claude/.mcp.json

# Check if @playwright/mcp is installed
npm list -g @playwright/mcp
```

### Connection Issues
```bash
# Test CDP endpoint from workspace
curl -v http://playwright:9222/json/version
```

## Security Considerations

**Workspace Container:**
- ✅ Strict iptables firewall blocks unauthorized outbound connections
- ✅ Only whitelisted domains: GitHub, npm registry, Anthropic APIs, VS Code services, intelephense.com
- ✅ Runs as non-root user (`node`)
- ✅ Cannot access arbitrary websites (by design)

**Playwright Container:**
- ⚠️ No firewall restrictions (required for testing websites)
- ✅ Network isolated from host (only workspace can access it)
- ✅ Resource limited (2GB RAM, 2 CPU cores)
- ✅ Port 9222 not exposed to host (internal only)

**Fetch Container:**
- ✅ SSRF blocklist via iptables (RFC1918/loopback/link-local blocked)
- ✅ Application-layer IP validation (scheme check + hostname resolution check before request)
- ✅ Fetched content wrapped in UNTRUSTED EXTERNAL CONTENT markers (prompt injection mitigation)
- ✅ Response truncated at 50 000 chars (reduces injection surface)
- ⚠️ Otherwise unrestricted outbound internet access (required for fetching arbitrary URLs)
- ✅ Network isolated from host (only workspace can access it)
- ✅ Resource limited (512MB RAM, 1 CPU)
- ✅ Port 8808 not exposed to host (internal only)

**llama.cpp Container:**
- ✅ Port 8080 not exposed to host (internal Docker network only)
- ✅ Network isolated from external access
- ✅ GPU device access limited to `/dev/dri`
- ✅ No internet access required for operation
- ⚠️ Host directory mounted for models (ensure models are from trusted sources)
- ⚠️ Consumes GPU resources even when idle

**Recommendations:**
- Only enable optional services (Playwright, fetch, llama.cpp) when actively needed
- Disable them when not in use by removing from `runServices`
- For llama.cpp: only load models from trusted sources to prevent model-based attacks

## Joomla Devcontainer

The `joomla/` template provides a full PHP development stack for Joomla (and general PHP) development.

### Services

| Service | Image | Purpose |
|---------|-------|---------|
| `web.local` | `thecodingmachine/php:8.5-v5-apache-node24` | PHP 8.5 + Apache web server with Node 24, workspace at `/var/www/html` |
| `caddy` | `caddy:2` | Reverse proxy with automatic internal TLS for `.test` domains |
| `mysql` | `mysql:8.0` | MySQL 8.0 database (`root` / `root`) |
| `phpmyadmin` | `phpmyadmin:latest` | Web-based database management |
| `maildev` | `maildev/maildev` | Catches outgoing mail for inspection during development |

### URLs

After adding host entries (see setup below), services are available at:

- **Application**: `https://example.test`
- **phpMyAdmin**: `https://pma.example.test`
- **Maildev**: `https://maildev.example.test`

> **Note:** `example.test` is a placeholder. Replace it with your project's domain in the `Caddyfile` and your hosts file / dnsmasq config.

### Setup

1. **Add hosts entries** on your host machine (or use dnsmasq to map `*.test → 127.0.0.1`):

   ```
   # /etc/hosts (Linux/macOS) or C:\Windows\System32\drivers\etc\hosts (Windows)
   127.0.0.1 example.test maildev.example.test pma.example.test
   ```

   Alternatively, configure dnsmasq:
   ```
   # /etc/dnsmasq.d/test.conf
   address=/.test/127.0.0.1
   ```

2. **Configure ports** (optional — required if running multiple instances in parallel on the same domain):

   ```bash
   cp joomla/.devcontainer/.env.example joomla/.devcontainer/.env
   # Edit CADDY_HTTP_PORT and CADDY_HTTPS_PORT as needed
   ```

3. **Open in VS Code** and select "Reopen in Container" when prompted.

### Xdebug

Xdebug is pre-configured in the `web.local` container and can be triggered on demand:
- **Trigger mode**: `start_with_request=trigger`
- **IDE key**: `VSCODE`

### Source Code

The project source is mounted from the host at `../../src` (relative to `joomla/.devcontainer/`) into `/usr/src/project` inside the container.

### Trusting Caddy's Root CA on the Host System

Caddy generates a local root CA (stored in the `caddy_data` volume) and uses it to sign certificates for your `.test` domains via `tls internal`. Browsers and `curl` will show certificate warnings until the root CA is trusted by your system.

**Step 1 — Export the root CA from the Caddy container:**

```bash
docker compose -f joomla/.devcontainer/docker-compose.yml cp \
  caddy:/data/pki/authorities/local/root.crt \
  caddy-root-ca.crt
```

**Step 2 — Add it to the system trust store:**

_Fedora / RHEL / CentOS:_
```bash
sudo mv caddy-root-ca.crt /etc/pki/ca-trust/source/anchors/caddy-root-ca.crt
sudo update-ca-trust
```

_Debian / Ubuntu:_
```bash
sudo mv caddy-root-ca.crt /usr/local/share/ca-certificates/caddy-root-ca.crt
sudo update-ca-certificates
```

**Step 3 — Verify:**

```bash
curl -v https://example.test
# Look for: * SSL certificate verify ok.
```

> **Note:** Browsers (Chrome, Firefox) manage their own certificate stores. You may need to import `caddy-root-ca.crt` into the browser manually — or restart the browser after updating the system store (Chrome reads the system store on Linux).

> **Multiple Caddy instances:** Each Caddy container generates its own root CA. If you run several Joomla devcontainer instances in parallel, export and trust the root CA from each one. Use a unique filename per project to avoid overwriting a previously trusted certificate:
> ```bash
> # Example for a second project
> sudo cp caddy-root-ca.crt /etc/pki/ca-trust/source/anchors/caddy-root-ca-myproject.crt
> sudo update-ca-trust
> ```

## Further Documentation

Further explanations about this devcontainer and usage can be found in [SimplySmart-IT/Dev-Utils/wiki/Claude-Code-DevContainer](https://git.simplysmart-it.de/SimplySmart-IT/Dev-Utils/wiki/Claude-Code-DevContainer).
