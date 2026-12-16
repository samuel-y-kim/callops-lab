#!/usr/bin/env bash
# Phase 4: give the VM a managed identity, harden Azure OpenAI (no keys), then prove AI works without a key.
# Usage: bash scripts/ai_keyless.sh     (answer "yes" twice)
cd "$(dirname "$0")/.." || exit 1
bash run.sh azapply || exit 1
bash run.sh aiapply || exit 1
for i in $(seq 1 10); do
  bash run.sh aitest | tee /tmp/ai.txt
  grep -q azure-openai /tmp/ai.txt && break
  echo "Azure is still switching on access - retry in 30s ($i/10)"; sleep 30
done
az cognitiveservices account list -g callops-rg-eastus --query "[].{name:name, keysDisabled:properties.disableLocalAuth}" -o table
