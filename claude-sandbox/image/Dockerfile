FROM node:22

ARG TZ
ENV TZ="$TZ"

ARG CLAUDE_CODE_VERSION=latest

# Install basic development tools and iptables/ipset
RUN apt-get update && apt-get install -y --no-install-recommends \
  less \
  git \
  procps \
  sudo \
  fzf \
  zsh \
  man-db \
  unzip \
  gnupg2 \
  gh \
  iptables \
  ipset \
  iproute2 \
  dnsutils \
  aggregate \
  jq \
  nano \
  vim \
  zip \
  lsb-release \
  ca-certificates \
  apt-transport-https \
  software-properties-common \
  wget \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

# Add Sury PHP repository and install PHP 8.5
RUN wget -qO /etc/apt/trusted.gpg.d/php.gpg https://packages.sury.org/php/apt.gpg && \
  echo "deb https://packages.sury.org/php/ $(lsb_release -sc) main" > /etc/apt/sources.list.d/php.list && \
  apt-get update && apt-get install -y --no-install-recommends \
  php8.5-cli \
  php8.5-common \
  php8.5-curl \
  php8.5-mbstring \
  php8.5-xml \
  php8.5-zip \
  php8.5-bcmath \
  php8.5-intl \
  php8.5-gd \
  php8.5-mysql \
  php8.5-pgsql \
  php8.5-sqlite3 \
  php8.5-ldap \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

# Ensure default node user has access to /usr/local/share
RUN mkdir -p /usr/local/share/npm-global && \
  chown -R node:node /usr/local/share

ARG USERNAME=node

# Persist bash history.
RUN SNIPPET="export PROMPT_COMMAND='history -a' && export HISTFILE=/commandhistory/.bash_history" \
  && mkdir /commandhistory \
  && touch /commandhistory/.bash_history \
  && chown -R $USERNAME /commandhistory

# Set `DEVCONTAINER` environment variable to help with orientation
ENV DEVCONTAINER=true

# Create workspace and config directories and set permissions
RUN mkdir -p /workspace /home/node/.claude && \
  chown -R node:node /workspace /home/node/.claude

WORKDIR /workspace

ARG GIT_DELTA_VERSION=0.18.2
RUN ARCH=$(dpkg --print-architecture) && \
  wget "https://github.com/dandavison/delta/releases/download/${GIT_DELTA_VERSION}/git-delta_${GIT_DELTA_VERSION}_${ARCH}.deb" && \
  sudo dpkg -i "git-delta_${GIT_DELTA_VERSION}_${ARCH}.deb" && \
  rm "git-delta_${GIT_DELTA_VERSION}_${ARCH}.deb"

# Set up non-root user
USER node

# Install global packages
ENV NPM_CONFIG_PREFIX=/usr/local/share/npm-global
ENV PATH=$PATH:/usr/local/share/npm-global/bin

# Install Playwright MCP server for Claude Code integration
RUN npm install -g @playwright/mcp

# Set the default shell to zsh rather than sh
ENV SHELL=/bin/zsh

# Set the default editor and visual
ENV EDITOR=nano
ENV VISUAL=nano

# Default powerline10k theme
ARG ZSH_IN_DOCKER_VERSION=1.2.1
RUN sh -c "$(wget -O- https://github.com/deluan/zsh-in-docker/releases/download/v${ZSH_IN_DOCKER_VERSION}/zsh-in-docker.sh)" -- \
  -p git \
  -p fzf \
  -a "source /usr/share/doc/fzf/examples/key-bindings.zsh" \
  -a "source /usr/share/doc/fzf/examples/completion.zsh" \
  -a "export PROMPT_COMMAND='history -a' && export HISTFILE=/commandhistory/.bash_history" \
  -x

# Add ~/.local/bin to PATH for claude binary (set before installation)
ENV PATH=/home/node/.local/bin:$PATH

# Install Claude using the recommended native installation method (optional)
RUN echo "Installing Claude (version: ${CLAUDE_CODE_VERSION})"; \
      curl --retry 5 --retry-delay 5 --retry-connrefused -fsSL https://claude.ai/install.sh | bash -s -- ${CLAUDE_CODE_VERSION} && \
      which claude && \
      claude --version;

# --- Default config files (agents, MCP, global Claude instructions) ---
# Managed in two phases:
#   Phase 1: Seeds /home/node/.claude/ for first-time volume creation
#            (Docker populates named volumes from the image only on initial mount)
#   Phase 2: Stages reference copies at /usr/local/share/claude-defaults/
#            (not shadowed by the volume). postStartCommand copies from here
#            into the volume on every container start.
RUN mkdir -p /home/node/.claude/agents/
COPY --chown=node:node agents/ /home/node/.claude/agents/
COPY --chown=node:node mcp.json /home/node/.claude/mcp.json
COPY --chown=node:node global-CLAUDE.md /home/node/.claude/CLAUDE.md

RUN mkdir -p /usr/local/share/claude-defaults/agents/
COPY --chown=node:node agents/ /usr/local/share/claude-defaults/agents/
COPY --chown=node:node mcp.json /usr/local/share/claude-defaults/mcp.json
COPY --chown=node:node global-CLAUDE.md /usr/local/share/claude-defaults/CLAUDE.md

# Copy and set up firewall script
COPY init-firewall.sh /usr/local/bin/

# Copy and set up git worktree script
COPY init-git-worktree.sh /usr/local/bin/

USER root
RUN chmod +x /usr/local/bin/init-firewall.sh && \
  chmod +x /usr/local/bin/init-git-worktree.sh && \
  echo "node ALL=(root) NOPASSWD: /usr/local/bin/init-firewall.sh" > /etc/sudoers.d/node-firewall && \
  echo "node ALL=(root) NOPASSWD: /usr/local/bin/init-git-worktree.sh" > /etc/sudoers.d/node-git-worktree && \
  chmod 0440 /etc/sudoers.d/node-firewall && \
  chmod 0440 /etc/sudoers.d/node-git-worktree

# Integrate git worktree env sourcing into .zshrc
USER node
RUN echo '' >> /home/node/.zshrc && \
  echo '# Git worktree environment variables (if exists)' >> /home/node/.zshrc && \
  echo 'if [ -f ~/.git-worktree-env ]; then' >> /home/node/.zshrc && \
  echo '  source ~/.git-worktree-env' >> /home/node/.zshrc && \
  echo 'fi' >> /home/node/.zshrc
