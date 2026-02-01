#!/usr/bin/env node
const http = require('http');
const httpProxy = require('http-proxy');

// Create a proxy server with selfHandleResponse for body rewriting
const proxy = httpProxy.createProxyServer({
  target: 'http://127.0.0.1:9223',
  ws: true, // Enable WebSocket proxying
  changeOrigin: false,
  selfHandleResponse: true // We'll handle the response to rewrite URLs
});

// Modify headers before proxying
proxy.on('proxyReq', (proxyReq, req, res, options) => {
  // Replace Host header to satisfy Chrome's CDP security check
  proxyReq.setHeader('Host', 'localhost:9223');
});

// Rewrite response bodies to replace localhost URLs with playwright URLs
proxy.on('proxyRes', (proxyRes, req, res) => {
  let body = [];

  proxyRes.on('data', (chunk) => {
    body.push(chunk);
  });

  proxyRes.on('end', () => {
    const bodyBuffer = Buffer.concat(body);
    let responseBody = bodyBuffer.toString();

    // Rewrite WebSocket URLs from localhost:9223 to the external hostname:9222
    // This makes CDP endpoint URLs work from other containers
    responseBody = responseBody
      .replace(/ws:\/\/localhost:9223/g, 'ws://playwright:9222')
      .replace(/localhost:9223/g, 'playwright:9222');

    // Set response headers
    res.writeHead(proxyRes.statusCode, proxyRes.headers);
    res.end(responseBody);
  });
});

// Handle errors
proxy.on('error', (err, req, res) => {
  console.error('Proxy error:', err);
  if (res && !res.headersSent) {
    res.writeHead(502, { 'Content-Type': 'text/plain' });
    res.end('Bad Gateway');
  }
});

// Create HTTP server
const server = http.createServer((req, res) => {
  proxy.web(req, res);
});

// Handle WebSocket upgrade
server.on('upgrade', (req, socket, head) => {
  // For WebSocket connections, rewrite the Host header
  req.headers.host = 'localhost:9223';
  proxy.ws(req, socket, head);
});

// Listen on all interfaces
const PORT = 9222;
server.listen(PORT, '0.0.0.0', () => {
  console.log(`CDP proxy listening on 0.0.0.0:${PORT}, forwarding to 127.0.0.1:9223`);
  console.log(`Rewriting URLs: localhost:9223 -> playwright:9222`);
});

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('Shutting down CDP proxy...');
  server.close(() => {
    process.exit(0);
  });
});
