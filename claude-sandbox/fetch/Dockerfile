FROM node:24-alpine

RUN apk add --no-cache python3 py3-pip iptables ip6tables

RUN pip3 install mcp-server-fetch --break-system-packages

RUN npm install -g supergateway

# Create non-root user for running the proxy after firewall init
RUN adduser -D -h /home/fetch fetch

COPY init-fetch-firewall.sh /usr/local/bin/init-fetch-firewall.sh
COPY mcp-fetch-proxy.py /usr/local/bin/mcp-fetch-proxy.py
RUN chmod +x /usr/local/bin/init-fetch-firewall.sh /usr/local/bin/mcp-fetch-proxy.py

EXPOSE 8808

# Firewall init requires root; after that, drop privileges to 'fetch' user.
CMD ["/bin/sh", "-c", "/usr/local/bin/init-fetch-firewall.sh && su -s /bin/sh fetch -c 'supergateway --stdio \"python3 /usr/local/bin/mcp-fetch-proxy.py\" --port 8808'"]
