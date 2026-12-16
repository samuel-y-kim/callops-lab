#!/usr/bin/env bash
# One-command runner. Output is saved to logs/<step>.log so Claude can read it directly.
# Usage: bash run.sh <step>
#   local   - start app + Prometheus + Grafana with Docker
#   smoke   - smoke test the local app
#   k8s     - Kubernetes: kind cluster, 2 replicas, health check (k8sdown removes it)
#   tfplan  - terraform init + plan for AWS
#   tfapply - terraform apply for AWS (you confirm with "yes")
#   destroy - terraform destroy for AWS
#   azplan / azapply / azdestroy - same for Azure
#   vpnplan / vpnapply / vpndestroy - AWS<->Azure VPN (apply after aws+azure, destroy first)
#   haplan / haapply / hatest / hadestroy - phase 3a: ALB + Auto Scaling Group across 2 AZs, failover test
source "$(dirname "$0")/scripts/tfenv.sh"   # Terraform working data on the Linux disk (fast on WSL)
set -uo pipefail
cd "$(dirname "$0")"
mkdir -p logs
STEP="${1:-}"
LOG="logs/${STEP}.log"
{
  echo "=== $STEP @ $(date) ==="
  case "$STEP" in
    local)   docker --version; docker compose up -d --build && docker compose ps ;;
    smoke)   bash scripts/smoke_test.sh http://localhost:8000 ;;
    k8s)
      export PATH="$HOME/.local/bin:$PATH"; mkdir -p "$HOME/.local/bin"
      if ! command -v kind >/dev/null; then
        curl -sLo "$HOME/.local/bin/kind" https://kind.sigs.k8s.io/dl/v0.25.0/kind-linux-amd64 && chmod +x "$HOME/.local/bin/kind"; fi
      if ! command -v kubectl >/dev/null; then
        curl -sLo "$HOME/.local/bin/kubectl" "https://dl.k8s.io/release/$(curl -sL https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl" && chmod +x "$HOME/.local/bin/kubectl"; fi
      kind version && kubectl version --client
      kind get clusters | grep -q '^callops$' || kind create cluster --name callops
      # --provenance/--sbom=false: plain single-platform image (kind can't load attestation manifests reliably)
      docker build --provenance=false --sbom=false -t callops-lab:local app
      docker save callops-lab:local -o /tmp/callops-image.tar
      kind load image-archive /tmp/callops-image.tar --name callops
      kubectl apply -f k8s/app.yaml
      kubectl rollout restart deployment/callops
      kubectl rollout status deployment/callops --timeout=120s
      kubectl get pods -o wide
      echo '--- pod logs ---'; kubectl logs -l app=callops --tail=30 --previous 2>/dev/null || kubectl logs -l app=callops --tail=30
      echo '--- pod events ---'; kubectl describe pods -l app=callops | tail -25
      kubectl port-forward service/callops 8080:80 >/dev/null 2>&1 & PF=$!
      sleep 4; curl -s http://localhost:8080/health; echo; kill $PF 2>/dev/null || true ;;
    k8sdown) export PATH="$HOME/.local/bin:$PATH"; kind delete cluster --name callops ;;
    tfplan)  cd terraform/aws && terraform fmt && terraform init -input=false && terraform plan -input=false ;;
    tfapply) cd terraform/aws && terraform apply ;;
    destroy) cd terraform/aws && terraform destroy ;;
    azplan) export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv);    cd terraform/azure && terraform fmt && terraform init -input=false && terraform plan -input=false ;;
    azapply) export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv);   cd terraform/azure && terraform apply ;;
    azdestroy) export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv); cd terraform/azure && terraform destroy ;;
    azfix)
      # Self-healing Azure deploy: stops if another terraform/az job is running, then
      # applies with up to 4 attempts, waiting 45s between them (Azure API lag / capacity blips).
      export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
      if pgrep -af "terraform (apply|destroy)|az group delete" | grep -v pgrep; then
        echo "STOP: another terraform/az job is running (listed above). Close it with Ctrl+C in that tab, then rerun."; exit 1
      fi
      cd terraform/azure && terraform init -input=false >/dev/null
      # Try sizes in order until Azure has capacity; retry transient errors once per size
      ok=0
      for size in Standard_B2ats_v2 Standard_B2s Standard_B2ls_v2 Standard_D2as_v5 Standard_D2s_v5; do
        for i in 1 2; do
          echo "--- size $size, attempt $i ---"
          if terraform apply -auto-approve -input=false -var "vm_size=$size"; then ok=1; break 2; fi
          sleep 30
        done
      done
      [ "$ok" = 1 ] && echo "AZURE DEPLOYED with $size" || echo "AZURE FAILED on all sizes"
      terraform output app_url ;;
    vpnplan)    export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv); cd terraform/vpn && export TF_VAR_azure_location=$(grep -oP "location\s*=\s*\"\K[^\"]+" ../azure/chosen.auto.tfvars) && terraform fmt && terraform init -input=false && terraform plan -input=false ;;
    vpnapply)   export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv); cd terraform/vpn && export TF_VAR_azure_location=$(grep -oP "location\s*=\s*\"\K[^\"]+" ../azure/chosen.auto.tfvars) && terraform apply ;;
    vpndestroy) export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv); cd terraform/vpn && export TF_VAR_azure_location=$(grep -oP "location\s*=\s*\"\K[^\"]+" ../azure/chosen.auto.tfvars) && terraform destroy ;;
    aiplan)    export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv); cd terraform/ai && export TF_VAR_azure_location=$(grep -oP "location\s*=\s*\"\K[^\"]+" ../azure/chosen.auto.tfvars) && terraform fmt && terraform init -input=false && terraform plan -input=false ;;
    aiapply)   export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv); cd terraform/ai && export TF_VAR_azure_location=$(grep -oP "location\s*=\s*\"\K[^\"]+" ../azure/chosen.auto.tfvars) && terraform apply ;;
    aidestroy) export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv); cd terraform/ai && export TF_VAR_azure_location=$(grep -oP "location\s*=\s*\"\K[^\"]+" ../azure/chosen.auto.tfvars) && terraform destroy ;;
    aitest)
      # Restart the local app with Azure OpenAI settings (key never printed), then send a test call
      export ARM_SUBSCRIPTION_ID=$(az account show --query id -o tsv)
      export AZURE_OPENAI_ENDPOINT=$(cd terraform/ai && export TF_VAR_azure_location=$(grep -oP "location\s*=\s*\"\K[^\"]+" ../azure/chosen.auto.tfvars) && terraform output -raw endpoint)
      export AZURE_OPENAI_DEPLOYMENT=$(cd terraform/ai && export TF_VAR_azure_location=$(grep -oP "location\s*=\s*\"\K[^\"]+" ../azure/chosen.auto.tfvars) && terraform output -raw deployment)
      export AZURE_OPENAI_AUTH=token  # phase 4: API keys are disabled; use a short-lived Entra ID token
      export AZURE_OPENAI_TOKEN=$(az account get-access-token --resource https://cognitiveservices.azure.com --query accessToken -o tsv)
      docker compose up -d --build --force-recreate app && for i in $(seq 1 30); do curl -sf localhost:8000/health >/dev/null && break; sleep 2; done
      curl -s localhost:8000/health; echo
      curl -s -X POST localhost:8000/calls -H 'Content-Type: application/json' \
        -d '{"caller":"ai-test","transcript":"Hi, my internet has been down for two days and I work from home. I need a technician today or I will cancel my plan."}'; echo ;;
    haplan)    cd terraform/ha && [ -f .terraform.lock.hcl ] || cp ../aws/.terraform.lock.hcl .; terraform fmt && terraform init -input=false && terraform plan -input=false -var-file=../aws/terraform.tfvars -var deletion_protection=false ;;
    haapply)   cd terraform/ha && [ -f .terraform.lock.hcl ] || cp ../aws/.terraform.lock.hcl .; terraform init -input=false && terraform apply -var-file=../aws/terraform.tfvars -var deletion_protection=false ;;
    hatest)    ALB=$(cd terraform/ha && terraform output -raw alb_dns); ASG=$(cd terraform/ha && terraform output -raw asg_name)
               bash scripts/ha_failover_test.sh "$ALB" "$ASG" graceful 180
               echo "--- waiting 150s for the replacement instance to become healthy ---"; sleep 150
               bash scripts/ha_failover_test.sh "$ALB" "$ASG" crash 180 ;;
    hadestroy) cd terraform/ha && terraform apply -auto-approve -var-file=../aws/terraform.tfvars -var deletion_protection=false -target=aws_lb.app && terraform destroy -var-file=../aws/terraform.tfvars -var deletion_protection=false ;;
    *) echo "Unknown step. Use: local | smoke | k8s | k8sdown | tfplan | tfapply | destroy | azplan | azapply | azfix | azdestroy | vpnplan | vpnapply | vpndestroy | aiplan | aiapply | aitest | aidestroy | haplan | haapply | hatest | hadestroy"; exit 1 ;;
  esac
  echo "=== exit code: $? ==="
} 2>&1 | tee "$LOG"
