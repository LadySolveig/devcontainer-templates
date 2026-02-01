FROM mcr.microsoft.com/playwright:v1.55.0-jammy

# Install system dependencies
RUN apt-get update && apt-get install -y \
    xvfb \
    curl \
    procps \
    && rm -rf /var/lib/apt/lists/*

# Create app directory
WORKDIR /app

# Create directories for artifacts
RUN mkdir -p /app/screenshots /app/videos /app/traces

# Copy package.json first for better caching
COPY package.json /app/

# Install Node.js dependencies (includes playwright)
RUN npm install

# Install Playwright browsers (chromium, firefox, webkit)
RUN npx playwright install chromium firefox webkit

# Copy startup, proxy, and health check scripts
COPY start-xvfb.sh /app/
COPY cdp-proxy.js /app/
COPY healthcheck.sh /app/

# Make scripts executable
RUN chmod +x /app/start-xvfb.sh /app/cdp-proxy.js /app/healthcheck.sh

# Expose API port
EXPOSE 3000

# Start Xvfb and the server
CMD ["/app/start-xvfb.sh"]
