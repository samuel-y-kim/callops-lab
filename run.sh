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
    azplan)    cd terraform/azure && terraform fmt && terraform init -input=false && terraform plan -input=false ;;
    azapply)   cd terraform/azure && terraform apply ;;
    azdestroy) cd terraform/azure && terraform destroy ;;
    *) echo "Unknown step. Use: local | smoke | k8s | k8sdown | tfplan | tfapply | destroy | azplan | azapply | azdestroy"; exit 1 ;;
  esac
  echo "=== exit code: $? ==="
} 2>&1 | tee "$LOG"
