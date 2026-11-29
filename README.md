# Task Manager: a production-style Cloud & DevOps project

A small task-management web app (React + Node.js + PostgreSQL) used as the vehicle to learn and demonstrate the full DevOps chain: from a laptop to the cloud, with infrastructure as code, automated pipelines, containers orchestration and monitoring.

The application is intentionally simple. The goal of the project is **how it is built, shipped, deployed and observed**, not the features.

> **Status legend:** ✅ done · 🚧 in progress · 🔜 planned
> This README is updated at the end of every phase. Anything marked 🔜 describes the target design, not something that already exists.

---

## Table of contents

1. [Roadmap and status](#roadmap-and-status)
2. [Target architecture](#target-architecture)
3. [Tech stack](#tech-stack)
4. [Repository structure](#repository-structure)
5. [Run it locally](#run-it-locally)
6. [Configuration](#configuration)
7. [API](#api)
8. [Phase details](#phase-details)
9. [Security practices](#security-practices)
10. [Failure drills](#failure-drills)
11. [Author](#author)

---

## Roadmap and status

| # | Phase | Goal | Status |
|---|-------|------|--------|
| 1 | Application | React frontend, Node/Express REST API, PostgreSQL | ✅ |
| 2 | Linux | Deploy manually on a Linux VM (SSH, systemd, logs) | ✅ |
| 3 | Docker | Containerize frontend, backend and database with Docker Compose | ✅ |
| 4 | AWS | Run on EC2, then add VPC, IAM, RDS, S3, Load Balancer, CloudWatch | ✅ |
| 5 | Terraform | Describe all AWS infrastructure as code | 🔜 |
| 6 | CI/CD | GitHub Actions: test, build image, deploy on every push | 🔜 |
| 7 | Kubernetes | Run the stack on Kubernetes with Helm | 🔜 |
| 8 | Monitoring | Prometheus, Grafana and centralized logs | 🔜 |

**Phase 1 progress**

- ✅ Git repository on GitHub, SSH authentication
- ✅ PostgreSQL 16 installed locally, dedicated non-admin role and database
- ✅ Express server with `GET /health`, port read from the `PORT` environment variable
- ✅ `/health` checks the database connection and reports it (the app must not crash when the database is down)
- ✅ Configuration from `.env`, `.env.example`
- ✅ User registration and login (JWT)
- ✅ Tasks CRUD
- ✅ React frontend

---

## Target architecture

```mermaid
flowchart TD
    U["User (browser)"] --> LB["Load Balancer"]
    LB --> FE["Frontend (React, served by Nginx)"]
    LB --> BE["Backend API (Node.js / Express)"]
    BE --> DB[("PostgreSQL")]
    BE --> M["/metrics"]
    M --> P["Prometheus"]
    P --> G["Grafana"]
    BE --> L["Logs"]
    L --> LA["Log aggregation and dashboard"]
```

**Delivery pipeline (target)**

```mermaid
flowchart LR
    A["git push"] --> B["GitHub Actions"]
    B --> C["Lint and tests"]
    C --> D["Docker build"]
    D --> E["Push image to registry"]
    E --> F["Deploy to AWS"]
```

The infrastructure behind it is created by Terraform, never by hand in the console.

---

## Tech stack

| Layer | Technology |
|-------|-----------|
| Frontend | React |
| Backend | Node.js, Express |
| Database | PostgreSQL 16 |
| Containers | Docker, Docker Compose |
| Cloud | AWS (EC2, VPC, IAM, Security Groups, RDS, S3, Load Balancer, CloudWatch) |
| Infrastructure as Code | Terraform |
| CI/CD | GitHub Actions |
| Orchestration | Kubernetes, Helm |
| Monitoring | Prometheus, Grafana, log aggregation |

---

## Repository structure

**Today**

```
task-manager/
├── backend/
│   ├── db/
│   │   └── schema.sql
│   ├── middleware/
│   │   └── auth.js
│   ├── routes/
│   │   ├── auth.js
│   │   └── tasks.js
│   ├── db.js
│   ├── server.js
│   ├── package.json
│   └── .env.example
├── frontend/
│   ├── index.html
│   ├── vite.config.js
│   └── src/
│       ├── main.jsx
│       ├── api.js
│       ├── App.jsx
│       └── style.css
├── scripts/
│   └── smoke-test.sh
└── README.md
```

**Target**

```
task-manager/
├── frontend/
│   ├── Dockerfile
│   └── ...
├── backend/
│   ├── Dockerfile
│   ├── server.js
│   └── ...
├── docker-compose.yml
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── terraform.tfvars        
├── k8s/                        (manifests or Helm chart)
├── .github/
│   └── workflows/
│       └── ci-cd.yml
├── monitoring/                 (Prometheus and Grafana configuration)
└── README.md
```

---

## Run it locally

### Prerequisites

- Node.js (LTS) and npm
- PostgreSQL 16
- Git

### 1. Database

Create a dedicated role and database. The application must never connect as the `postgres` admin user.

```bash
sudo -u postgres psql
```

```sql
CREATE ROLE taskmanager_user WITH LOGIN;
\password taskmanager_user
CREATE DATABASE taskmanager OWNER taskmanager_user;
```

Check the connection the way the application will use it (over TCP):

```bash
psql -h localhost -U taskmanager_user -d taskmanager
```

### 2. Backend

```bash
cd backend
npm install
npm start
```

```bash
curl -i localhost:3000/health
```

Expected response:

```json
{"status":"ok"}
```

The port comes from the environment, with `3000` as the default:

```bash
PORT=4000 npm start
```

---

## Run it on a Linux VM



## Deploy to AWS EC2

Phase 4 runs the Docker stack on an EC2 instance (t3.micro, Ubuntu 24.04) using the AWS CLI.

### Prerequisites

- AWS account (Free Plan, $100 credits)
- IAM user `taskmanager-deploy` with EC2 permissions (least privilege)
- AWS CLI v2 configured: `aws configure` (Access Key ID, Secret, region)

### Infrastructure

- **EC2 instance**: `t3.micro`, Ubuntu 24.04 LTS
- **Security group** `taskmanager-sg`: SSH (port 22, your IP only), HTTP (port 8080, `0.0.0.0/0`)
- **Key pair** `taskmanager-key`: SSH access

### Steps

1. **Create the security group**:
   ```bash
   aws ec2 create-security-group \
     --group-name taskmanager-sg \
     --description "Security group for Task Manager" \
     --vpc-id <VPC_ID>
   ```

2. **Allow SSH and HTTP 8080**:
   ```bash
   aws ec2 authorize-security-group-ingress --group-id <SG_ID> --protocol tcp --port 22 --cidr <YOUR_IP>/32
   aws ec2 authorize-security-group-ingress --group-id <SG_ID> --protocol tcp --port 8080 --cidr 0.0.0.0/0
   ```

3. **Create the key pair** (download the private key):
   ```bash
   aws ec2 create-key-pair --key-name taskmanager-key \
     --query 'KeyMaterial' --output text > ~/.ssh/taskmanager-key.pem
   chmod 400 ~/.ssh/taskmanager-key.pem
   ```

4. **Launch the instance**:
   ```bash
   aws ec2 run-instances \
     --image-id resolve:ssm:/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id \
     --instance-type t3.micro \
     --key-name taskmanager-key \
     --security-group-ids <SG_ID> \
     --tag-specifications 'ResourceType=instance,Tags=[{Key=Name,Value=task-manager}]'
   ```

5. **SSH into the instance**:
   ```bash
   ssh -i ~/.ssh/taskmanager-key.pem ubuntu@<PUBLIC_IP>
   ```

6. **Install Docker + Compose, clone the repo, create `.env`, then**:
   ```bash
   cd ~/task-manager
   docker compose up -d
   ```

7. **Open** `http://<PUBLIC_IP>:8080`.

### Lessons learned

- SSH source must be your current public IP (`/32`). The IP changes when you switch networks (hotspot, restart). Use AWS Console → "My IP" to update it.
- AWS STS regional endpoints may be blocked on some networks; use `--region us-east-1` for the global endpoint.
- AWS CLI must use `--no-cli-pager` or `--query` to avoid hanging in `less`.
- The EC2 instance keeps running after you close your laptop (it's in AWS, not local).

     
## Configuration

The application is configured **only through environment variables**. Nothing sensitive is written in the code or committed to Git. This is what makes the same image run unchanged on a laptop, in Docker, on AWS and in Kubernetes.

| Variable | Purpose | Status |
|----------|---------|--------|
| `PORT` | Port the API listens on (default `3000`) | ✅ |
| `DB_HOST` | PostgreSQL host | ✅ |
| `DB_PORT` | PostgreSQL port (default `5432`) | ✅ |
| `DB_NAME` | Database name | ✅ |
| `DB_USER` | Database user | ✅ |
| `DB_PASSWORD` | Database password | ✅ |
| `JWT_SECRET` | Secret used to sign login tokens | ✅ |

Locally the values live in a `.env` file that is listed in `.gitignore`. A `.env.example` file (variable names only, no values) is committed so anyone can see what is required.

---

## API

| Method | Route | Description | Auth | Status |
|--------|-------|-------------|------|--------|
| GET | `/health` | Service and database health | No | ✅ |
| POST | `/api/auth/register` | Create an account | No | ✅ |
| POST | `/api/auth/login` | Log in, receive a token | No | ✅ |
| GET | `/api/tasks` | List my tasks | Yes | ✅ |
| POST | `/api/tasks` | Create a task | Yes | ✅ |
| PUT | `/api/tasks/:id` | Update a task | Yes | ✅ |
| DELETE | `/api/tasks/:id` | Delete a task | Yes | ✅ |

`/health` is meant to be used by Docker healthchecks, the load balancer and Kubernetes probes. If the database is unreachable it must **report it** (not crash).

---

## Phase details

### Phase 2: Linux

Deploy the application by hand on a Linux VM, as if running it in production. Questions this phase has to answer:

- Connecting with SSH (keys, not passwords)
- Where the application lives on the filesystem
- Installing dependencies
- Providing environment variables safely
- Starting automatically at boot with a `systemd` service
- What happens when the process crashes (`Restart=on-failure`)
- Reading logs (`journalctl`)
- Troubleshooting a full disk (`df`, `du`)

### Phase 3: Docker

Fix "it works on my machine".

- `backend/Dockerfile` and `frontend/Dockerfile` (multi-stage builds, small images, non-root user)
- `docker-compose.yml` running three services: frontend, backend, PostgreSQL
- A named volume so database data survives container restarts
- Healthchecks and `depends_on` so the backend waits for the database
- The Node version in the Dockerfile matches the version used in development

### Phase 4: AWS

Start simple, then add services only when the project needs them.

```
Internet → EC2 → Docker → Application
```

Then, in this order:

1. **EC2** running the Docker Compose stack
2. **Security Groups** with minimal open ports
3. **IAM** users and roles with least privilege (no root account usage)
4. **VPC** with public and private subnets
5. **RDS** for PostgreSQL, reachable only from the backend
6. **S3** for static assets or backups
7. **Load Balancer** in front of the application
8. **CloudWatch** for logs, metrics and alarms

### Phase 5: Terraform

Goal: delete the whole AWS environment and recreate it with one command.

```
terraform/
├── main.tf
├── variables.tf
├── outputs.tf
└── terraform.tfvars
```

Workflow:

```bash
terraform init
terraform fmt
terraform validate
terraform plan
terraform apply
terraform destroy
```

Rules:

- State is stored remotely (S3), not on a laptop
- `*.tfstate`, `.terraform/` and any `*.tfvars` containing secrets are in `.gitignore`
- Every resource is defined in code; no manual changes in the AWS console
- Resources are tagged, and the environment is destroyed when not in use to control cost

### Phase 6: CI/CD

Replace the manual "SSH, pull, build, restart" routine with a pipeline.

```
git push → GitHub Actions → tests → Docker build → image → deploy to AWS
```

Planned workflow in `.github/workflows/ci-cd.yml`:

1. Trigger on push and pull request
2. Install dependencies, run lint and tests
3. Build the Docker images
4. Push the images to a registry (for example Amazon ECR)
5. Deploy to AWS on merges to `main`

Credentials are stored in GitHub Secrets, and AWS access uses short-lived credentials (OIDC) instead of long-lived access keys where possible.

### Phase 7: Kubernetes

Introduced only after Docker and the AWS deployment make sense. The question for each object is: *what problem does it solve for this application?*

| Object | Problem it solves |
|--------|-------------------|
| Pods and Deployments | Run several copies of the backend and replace failed ones |
| Services | Stable address and traffic distribution between copies |
| ConfigMaps | Non-secret configuration outside the image |
| Secrets | Database password and JWT secret outside the image |
| Ingress | One entry point routing to frontend and backend |
| Persistent Volumes | PostgreSQL data that survives pod restarts |
| Helm | Packaging and versioned releases of all of the above |

Which cluster to use (a local one such as kind or minikube first, then a managed or self-hosted one on AWS) is still to be decided.

### Phase 8: Monitoring

```
Application → /metrics → Prometheus → Grafana
Application → logs → log aggregation → dashboard
```

- The backend exposes request metrics (rate, errors, latency)
- Prometheus scrapes them, Grafana shows dashboards and alerts
- Logs are structured and collected in one place
- The tool for log aggregation is still to be decided

---

## Security practices

- No secrets in the repository, ever (`.env`, `*.tfvars` with secrets and state files are ignored)
- The application connects to the database with a dedicated, non-admin role
- SSH key authentication only
- Least-privilege IAM and minimal Security Group rules
- Database not exposed to the internet
- The repository is public, so any secret committed by mistake must be treated as leaked and rotated, since deleting the commit is not enough

---

## Failure drills

Once everything runs, the application is deliberately broken to practice investigating:

- Why is CPU high?
- Why are requests slow?
- Why did the container restart?
- Why can't the backend connect to PostgreSQL?
- The server is running out of disk space: what is using it?
- What happens to `/health` when the database is stopped?

Each drill will be documented here with symptoms, investigation steps and the fix.

---

## Troubleshooting log

Real problems hit while building the project, and how each one was solved.

| Symptom | Cause | Fix |
|---------|-------|-----|
| `git@github.com: Permission denied (publickey)` | The public key was never added to my GitHub account. `ssh -v` showed the key was offered, but GitHub did not know it | Added `~/.ssh/id_ed25519.pub` in GitHub → Settings → SSH keys |
| `ERROR: Repository not found` on `git push` | The repository did not exist on GitHub yet (GitHub returns the same message for a missing repo and for missing access) | Created the repository, then pushed |
| `Cannot find module ... server.js` (`MODULE_NOT_FOUND`) | Ran `node server.js` from the wrong directory | `cd backend` first |
| `password authentication failed for user` | Forgot the role password (PostgreSQL only stores a hash) | Reset it as the admin with `\password` |
| `ssh -T git@github.com` hung, then `Could not resolve hostname` | TODO | TODO |
| `psql: command not found` | `postgresql-16` package not installed (only `postgresql-common` was present) | Added PGDG repo, `apt install postgresql-16`, then `pg_createcluster 16 main --start` (cluster 16 on port 5433) |
| `permission denied for schema public` | PostgreSQL 15+ revokes `CREATE` on schema `public` from `PUBLIC`; database owner alone is not enough | `GRANT ALL PRIVILEGES ON SCHEMA public TO taskmanager_user;` + `ALTER DEFAULT PRIVILEGES` for future tables |
| App connects to wrong cluster (5432 instead of 5433) | `.env` had `DB_PORT=5432` (cluster 14) | Set `DB_PORT=5433` (cluster 16) |
| systemd: `status=217/USER` | `User=project` but systemd could not switch to it (home dir permissions) | Used `User=root` temporarily |
| systemd: `status=0/SUCCESS` + `Deactivated successfully` every 5s (`NRestarts=166`) | `node server.js` exits 0 after `app.listen()` under systemd (no TTY) | `ExecStart=/bin/bash -c 'exec /home/project/.nvm/versions/node/v26.13.1/bin/node server.js'` + `Restart=always` |
| `curl: (7) Failed to connect` to port 3000 | systemd service not running (crash loop) | `sudo systemctl status task-manager.service` + `journalctl -u task-manager.service` |
| AWS CLI hangs on `eu-north-1` (timeout) | Hotspot blocks the regional endpoint; DNS returns IPv6 (NAT64) | Force `--region us-east-1` (global endpoint) or use the AWS Console |
| `curl` to `sts.amazonaws.com` times out | `/etc/hosts` had `18.196.0.0` (network address, not a host) | Remove the line from `/etc/hosts` |
| SSH to EC2 times out | Security group SSH rule has the old IP (`197.7.46.156`), not the new one | Update to the current IP (AWS Console → "My IP") |
| `<13.60.53.146>` syntax error in bash | `<` is a redirection, not part of the IP | Use `13.60.53.146/32` (no angle brackets) |


**Lesson:** read the error literally, and separate DNS problems, network problems and authentication problems before changing anything.

## Author

**Yesser Boubakri**: [github.com/yesserboubakri](https://github.com/yesserboubakri)

Built as a hands-on learning project: every phase starts from a real problem, and the tool that solves it is introduced only then.