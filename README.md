# CallOps Lab — Multi-Cloud Deployment of a Contact-Center AI Service

A DevOps portfolio project: a small call-summary API for contact centers, deployed with
**Docker**, **Terraform (AWS + Azure)**, **GitHub Actions CI/CD**, and **Prometheus/Grafana**
monitoring, with an operations runbook and a shift-handoff process for global teams.

> The app is deliberately tiny. The project is about **how it's deployed, secured, monitored
> and operated**.

## Architecture

```
 Laptop / "on-prem DC"           GitHub Actions
 ┌────────────────────┐  push →  ┌──────────────────────────────┐
 │ docker-compose:    │          │ test → build → smoke test →  │
 │ app + Prometheus + │          │ push image (GHCR) →          │
 │ Grafana            │          │ terraform fmt/validate       │
 └────────────────────┘          └──────────────┬───────────────┘
                                                │
             ┌──────────────────────────────────┴───────────────┐
             ▼                                                  ▼
 AWS (us-east-1)                                    Azure (eastus)
 VPC 10.20.0.0/16                                   VNet 10.30.0.0/16
 ├─ public subnet → IGW → EC2 (Docker)              ├─ subnet + NSG
 ├─ private subnet (reserved for DB)                └─ Linux VM (Docker)
 ├─ security group: port 8000 from my IP only
 └─ IAM role → SSM Session Manager (no SSH)
                     │
                     └──► Azure OpenAI (optional AI summaries, with fallback)
```

## Skills covered

| Area | Where |
|---|---|
| AWS networking, IAM, EC2 | `terraform/aws/` |
| Azure networking, VMs | `terraform/azure/` |
| Infrastructure as Code | `terraform/` |
| CI/CD | `.github/workflows/ci.yml` |
| Containers | `app/Dockerfile`, `docker-compose.yml`, `k8s/` |
| Linux & scripting | `scripts/`, `user_data.sh.tpl` |
| Monitoring & alerting | `monitoring/`, `/metrics` endpoint |
| AI service deployment | Azure OpenAI hook + graceful fallback in `app/main.py` |
| Operations & teamwork | `docs/runbook.md`, `docs/handoff-template.md` |

---

## Run it

### Step 1 — Local "data center" (Docker)
```bash
docker compose up -d --build
bash scripts/smoke_test.sh http://localhost:8000
```
- App: http://localhost:8000/docs
- Prometheus: http://localhost:9090 → Status → Targets should show `callops-app` **UP**
- Grafana: http://localhost:3000 (admin / change-me-locally) → add Prometheus data source `http://prometheus:9090`

### Step 2 — Push to GitHub (triggers CI)
```bash
cd terraform/aws && terraform fmt && cd ../azure && terraform fmt && cd ../..
git init && git add . && git commit -m "CallOps Lab: initial deployment project"
git branch -M main
git remote add origin https://github.com/YOUR-USERNAME/callops-lab.git
git push -u origin main
```
Check the **Actions** tab — all jobs should be green.

### Step 3 — Deploy to AWS
```bash
cd terraform/aws
cp terraform.tfvars.example terraform.tfvars   # put in your IP (curl ifconfig.me) and repo URL
terraform init
terraform plan
terraform apply
```
Wait about 3 minutes, then open the `app_url` output.

Get a shell on the server without SSH:
```bash
aws ssm start-session --target $(terraform output -raw instance_id)
```

### Step 4 — Clean up (avoid charges)
```bash
terraform destroy
```

### Azure
The Azure code is checked by CI (`terraform validate`). To deploy once you have an account:
`az login`, set `ARM_SUBSCRIPTION_ID`, fill in a `terraform.tfvars`, then `terraform apply`.

### Optional: Azure OpenAI
Set `AZURE_OPENAI_ENDPOINT`, `AZURE_OPENAI_KEY`, and `AZURE_OPENAI_DEPLOYMENT` as environment
variables. Without them, the app uses a free rule-based summary.

---

## Design decisions (interview talking points)

- **No SSH port open.** Admin access goes through AWS SSM Session Manager with an IAM role,
  so there are no keys to leak and every session is logged.
- **IMDSv2 required** on EC2, which blocks a common credential-theft attack (SSRF).
- **Security group allows only my IP** on the app port. In production this would sit behind
  a load balancer and a WAF.
- **No NAT gateway** (about $32/month). The private subnet is ready for a database.
- **Same container everywhere**: laptop, AWS and Azure run the same Dockerfile.
- **AI fails gracefully**: if Azure OpenAI is down, calls still get summarized and an alert
  fires (`AIFallbackActive`). The service degrades instead of going down.
- **CI checks infrastructure too**: `terraform fmt` + `validate` run on every push, so broken
  infrastructure code never reaches `main`.
- **Secrets stay out of git**: `.tfvars` and state files are git-ignored.

## Next steps
- Remote Terraform state in S3 with DynamoDB locking
- Application Load Balancer + Auto Scaling Group across two availability zones
- Deploy from CI to AWS using GitHub OIDC (no long-lived AWS keys)
- EKS/AKS deployment using `k8s/app.yaml`
- Site-to-site VPN from the VPC to an on-prem network
