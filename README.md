# ☁️ ShopCloud — AWS Auto Scaling & Load Balancing Demo App

A full-stack e-commerce demo app built specifically for learning AWS Auto Scaling and Load Balancing.

## 🚀 Quick Start (Local)

```bash
npm install
npm start
# Visit http://localhost:3000
```

## 🏗️ AWS Architecture

```
Internet
   │
   ▼
[Application Load Balancer]  ← port 80
   │         │
   ▼         ▼
[EC2 #1]  [EC2 #2]          ← port 3000 (this app)
   └── Auto Scaling Group ──┘
           │
    [CloudWatch Alarms]
    CPU > 60% → Scale Out
    CPU < 30% → Scale In
```

## 📡 API Endpoints

| Method | Path | Purpose |
|--------|------|---------|
| GET | /health | ALB health check |
| GET | /api/instance-info | Which EC2 is responding |
| GET | /api/products | Product catalog |
| POST | /api/orders | Place an order |
| GET | /api/orders | Recent orders |
| POST | /api/stress | Spike CPU (trigger scaling!) |
| GET | /api/stress/status | Check stress status |

## 🎯 AWS Setup Steps

1. **Launch Template** — AMI: Amazon Linux 2, Type: t2.micro, User Data: contents of `install.sh`
2. **Target Group** — HTTP, Port 3000, Health check: `/health`
3. **Load Balancer** — ALB, Internet-facing, port 80 → Target Group
4. **Auto Scaling Group** — Min 1 / Desired 2 / Max 4, attach Target Group
5. **Scaling Policy** — Target tracking, CPU = 50%

## 🔥 Testing

- **Load Balancing**: Refresh the page multiple times → watch Instance ID change in the top banner
- **Auto Scaling**: Go to Instance tab → Click "Stress CPU" for 60s → Watch AWS Console spin up a new instance

## 📁 Files

```
├── server.js       ← Express API + serving frontend
├── public/
│   └── index.html  ← Full UI (Products, Orders, Instance Monitor, Guide)
├── install.sh      ← EC2 User Data bootstrap script
├── package.json
└── README.md
```
