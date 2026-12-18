# CallOps Lab — Multi-Cloud Deployment of a Contact-Center AI Service

A DevOps portfolio project: a small call-summary API for contact centers, deployed with
**Docker**, **Terraform (AWS + Azure)**, **GitHub Actions CI/CD**, and **Prometheus/Grafana**
monitoring, with an operations runbook and a shift-handoff process for global teams.

> The app is deliberately tiny. The project is about **how it's deployed, secured, monitored
> and operated**.

## Where the lab stands (Dec 2026)

The lab grew into a hybrid data-center + multi-cloud deployment, tracked row by row against a
Senior DC & Cloud Deployment Engineer job description in
[`docs/requirements-matrix.md`](docs/requirements-matrix.md) (status per phase:
[`docs/phases/`](docs/phases/README.md); evidence per row: [`evidence/`](evidence/) and
[`docs/evidence-index.md`](docs/evidence-index.md)).

| Area | What runs, and how it was proven | Code |
|---|---|---|
| "On-prem" DC | Proxmox VE 9 host on Azure (nested KVM, ZFS, VLAN 10/20); Windows AD + Hyper-V host; nested ESXi 8 with an NFS datastore | `terraform/proxmox`, `terraform/onprem`, `scripts/proxmox/` |
| DC fabric | 2-spine / 2-leaf Nexus 9300v: OSPF underlay, iBGP EVPN, VXLAN VNI 10010/10020 + L3 VNI, anycast gateway; host-to-host L2 and routed pings across the fabric; border leaf eBGP to the DC edge (edge1: FRR + nftables zones, deny + log) | `network/nexus/`, `scripts/nexus_up.sh`, `scripts/edge_up.sh` |
| Cloud | AWS VPC + EC2, Azure VNet + VM; HA behind an ALB/ASG and an Azure LB; private subnet + NAT design tested | `terraform/aws`, `azure`, `ha`, `azure-ha`, `natdemo` |
| Hybrid | AWS ⇄ Azure active-active IPsec VPN with BGP (4 tunnels; tunnel loss 0 drops, instance loss ~3 s); DC fabric host reaches EC2 and the Azure VM by private IP through the border leaf and edge | `terraform/vpn`, `scripts/c3b_failover.sh`, `scripts/c4_dc_cloud.sh`, `docs/mops/MOP-001` |
| Resilience | Failover, backup and restore drills in both clouds; Ansible rollback drill | `scripts/*_drill*.sh`, `scripts/*failover*.sh` |
| Security | CIS hardening (Lynis, Windows CIS), Azure Policy NIST/ISO, AWS Config, Checkov in CI with a risk register for every accepted finding | `ansible/`, `terraform/compliance`, `docs/risk-register.md` |
| Migrations | ESXi → Proxmox move, hardware refresh with 0 failed requests, DC VM → AWS (VM Import) and → Azure (VHD), blue/green release with a live rollback | `scripts/esxi_up.sh`, `hw_refresh.sh`, `m3_migrate.sh`, `bluegreen_cutover.sh` |
| Firewalls | FortiGate-VM 7.6 (DC edge) with IPsec + BGP to AWS and to a Palo Alto VM-Series 12.1 in Azure; tested allow, deny + log, EICAR blocked on both, Palo Alto App-ID cutting non-HTTP bytes on the web port; deployed per test, then destroyed (PAYG) | `terraform/firewalls`, `scripts/fw_up.sh`, `scripts/fw_test.sh`, `scripts/pa_config.py` |
| Operations | MOPs with a rollback per step, change notice + post-change report, US ⇄ India shift handoff, RACI, status report | `docs/mops/`, `docs/templates/`, `docs/pmo/` |

Whole lab rebuilt from code in one run (M5: teardown 16 min, rebuild ~94 min). Status 2026-12-18: 69 of 69
matrix rows met; known lab limits are recorded in `docs/risk-register.md`. The original single-VM
quick start below still works.

## Architecture (original quick start)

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
- **No NAT gateway left running** (about $32/month). The private subnet + NAT design is proven
  on demand by `scripts/c5_nat_test.sh`, which builds it, tests egress, and destroys it.
- **Same container everywhere**: laptop, AWS and Azure run the same Dockerfile.
- **AI fails gracefully**: if Azure OpenAI is down, calls still get summarized and an alert
  fires (`AIFallbackActive`). The service degrades instead of going down.
- **CI checks infrastructure too**: `terraform fmt` + `validate` run on every push, so broken
  infrastructure code never reaches `main`.
- **Secrets stay out of git**: `.tfvars` and state files are git-ignored.

## Status and next steps

Done (v1.0.0, Dec 18, 2026; 69 of 69 requirements met):
- Remote Terraform state in S3 with native locking (`use_lockfile`, Terraform 1.10+, no DynamoDB table needed) and shared modules (A1)
- Deployment toolkit: customer stack from modules, dev/staging/prod per customer, PR → plan → approval → apply,
  Ansible for Nexus, FortiGate and Palo Alto from one YAML file ([guide](docs/toolkit/new-customer.md))
- GitHub OIDC roles in AWS (`terraform/cicd-oidc`), so CI needs no long-lived AWS keys
- Vendor NGFWs: FortiGate ⇄ AWS and Palo Alto in Azure deployed from `terraform/firewalls`; all 7 tests passed (F1–F4), then destroyed to stop cost
- Earlier: ALB + ASG across two AZs (HA), active-active AWS ⇄ Azure VPN (C3/C3b), DC ⇄ cloud via the border leaf (C4/N7), full rebuild (M5)

Next:
- Turn on CI deploys: set the repo variables `AWS_PLAN_ROLE_ARN` / `AWS_DEPLOY_ROLE_ARN` and the `staging` / `prod` approval environments (left off on purpose: the sample customers would deploy real instances)
- EKS/AKS deployment using `k8s/app.yaml`
