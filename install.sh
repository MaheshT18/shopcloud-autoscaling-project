#!/bin/bash
# ─────────────────────────────────────────────────────────────────
# EC2 User Data Bootstrap Script — AWS Auto Scaling Demo App
# Paste this into your Launch Template's User Data field
# ─────────────────────────────────────────────────────────────────

set -e
exec > /var/log/app-install.log 2>&1

echo "=== Starting ShopCloud App Installation ==="

# Update system
yum update -y

# Install Node.js 18
curl -fsSL https://rpm.nodesource.com/setup_18.x | bash -
yum install -y nodejs git

# Create app directory
mkdir -p /opt/shopcloud
cd /opt/shopcloud

# Write package.json
cat > package.json << 'PKGJSON'
{
  "name": "aws-autoscaling-demo",
  "version": "1.0.0",
  "main": "server.js",
  "scripts": { "start": "node server.js" },
  "dependencies": { "express": "^4.18.2" }
}
PKGJSON

# Install dependencies
npm install

# ── server.js ──────────────────────────────────────────────────
cat > server.js << 'SRVEOF'
const express = require('express');
const os = require('os');
const { execSync } = require('child_process');
const path = require('path');
const app = express();
const PORT = process.env.PORT || 3000;
app.use(express.json());
app.use(express.static(path.join(__dirname, 'public')));
function getInstanceId() {
  try { return execSync('curl -s --max-time 1 http://169.254.169.254/latest/meta-data/instance-id', { timeout: 1500 }).toString().trim(); }
  catch { return `local-${os.hostname()}`; }
}
function getAvailabilityZone() {
  try { return execSync('curl -s --max-time 1 http://169.254.169.254/latest/meta-data/placement/availability-zone', { timeout: 1500 }).toString().trim(); }
  catch { return 'local-zone'; }
}
function getPublicIP() {
  try { return execSync('curl -s --max-time 1 http://169.254.169.254/latest/meta-data/public-ipv4', { timeout: 1500 }).toString().trim(); }
  catch { return 'N/A'; }
}
function getCPUUsage() {
  const cpus = os.cpus();
  const total = cpus.reduce((acc, cpu) => acc + Object.values(cpu.times).reduce((a, b) => a + b, 0), 0);
  const idle = cpus.reduce((acc, cpu) => acc + cpu.times.idle, 0);
  return Math.round((1 - idle / total) * 100);
}
const products = [
  { id: 1, name: 'Wireless Headphones', price: 79.99, category: 'Electronics', stock: 120, img: '🎧' },
  { id: 2, name: 'Mechanical Keyboard', price: 129.99, category: 'Electronics', stock: 45, img: '⌨️' },
  { id: 3, name: 'Ergonomic Chair', price: 349.99, category: 'Furniture', stock: 30, img: '🪑' },
  { id: 4, name: 'Standing Desk', price: 499.99, category: 'Furniture', stock: 18, img: '🖥️' },
  { id: 5, name: 'Coffee Maker', price: 59.99, category: 'Kitchen', stock: 200, img: '☕' },
  { id: 6, name: 'Yoga Mat', price: 29.99, category: 'Fitness', stock: 300, img: '🧘' },
  { id: 7, name: 'Smart Watch', price: 199.99, category: 'Electronics', stock: 75, img: '⌚' },
  { id: 8, name: 'Backpack', price: 49.99, category: 'Travel', stock: 150, img: '🎒' },
];
const orders = [];
let requestCount = 0;
const startTime = Date.now();
app.get('/health', (req, res) => res.json({ status: 'healthy', timestamp: new Date().toISOString() }));
app.get('/api/instance-info', (req, res) => {
  requestCount++;
  res.json({ instanceId: getInstanceId(), availabilityZone: getAvailabilityZone(), publicIP: getPublicIP(),
    hostname: os.hostname(), platform: os.platform(), cpuCores: os.cpus().length, cpuUsage: getCPUUsage(),
    memoryTotal: Math.round(os.totalmem()/1024/1024), memoryFree: Math.round(os.freemem()/1024/1024),
    uptimeSeconds: Math.round((Date.now()-startTime)/1000), requestCount, nodeVersion: process.version });
});
app.get('/api/products', (req, res) => {
  const { category } = req.query;
  res.json(category ? products.filter(p => p.category === category) : products);
});
app.post('/api/orders', (req, res) => {
  const { productId, quantity, customerName } = req.body;
  const product = products.find(p => p.id === parseInt(productId));
  if (!product) return res.status(404).json({ error: 'Product not found' });
  if (quantity > product.stock) return res.status(400).json({ error: 'Insufficient stock' });
  const order = { orderId: `ORD-${Date.now()}`, product: product.name, quantity,
    total: (product.price * quantity).toFixed(2), customerName: customerName || 'Anonymous',
    servedBy: getInstanceId(), timestamp: new Date().toISOString() };
  orders.push(order); product.stock -= quantity;
  res.status(201).json(order);
});
app.get('/api/orders', (req, res) => res.json(orders.slice(-20).reverse()));
let stressActive = false;
app.post('/api/stress', (req, res) => {
  const { duration = 30 } = req.body;
  if (stressActive) return res.json({ message: 'Stress already running' });
  stressActive = true;
  const end = Date.now() + duration * 1000;
  function burn() { if (Date.now() < end) { for (let i=0; i<1e7; i++) Math.sqrt(i); setImmediate(burn); } else stressActive = false; }
  burn();
  res.json({ message: `CPU stress started for ${duration}s`, duration });
});
app.get('/api/stress/status', (req, res) => res.json({ active: stressActive, cpuUsage: getCPUUsage() }));
app.listen(PORT, () => console.log(`ShopCloud running on port ${PORT} — Instance: ${os.hostname()}`));
SRVEOF

# ── Create public dir and copy frontend ──────────────────────────
mkdir -p public
# NOTE: Copy your index.html into /opt/shopcloud/public/index.html
# Or use the version from the GitHub repo if you uploaded it

# ── Systemd Service ──────────────────────────────────────────────
cat > /etc/systemd/system/shopcloud.service << 'SVCEOF'
[Unit]
Description=ShopCloud AWS Demo App
After=network.target

[Service]
Type=simple
User=ec2-user
WorkingDirectory=/opt/shopcloud
ExecStart=/usr/bin/node server.js
Restart=always
RestartSec=5
Environment=PORT=3000
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
SVCEOF

# Fix permissions
chown -R ec2-user:ec2-user /opt/shopcloud

# Enable and start
systemctl daemon-reload
systemctl enable shopcloud
systemctl start shopcloud

echo "=== ShopCloud Installation Complete! ==="
echo "App running on port 3000"
