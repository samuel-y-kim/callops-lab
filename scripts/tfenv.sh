# Source this in your shell:  source scripts/tfenv.sh
# Speeds Terraform up on WSL by keeping its working data (.terraform: provider links, modules,
# backend settings) on the Linux disk instead of the Windows drive (/mnt/c).
# Code and state files (terraform.tfstate) stay in the repo exactly where they are.
export TF_PLUGIN_CACHE_DIR="$HOME/.terraform.d/plugin-cache"
export CHECKPOINT_DISABLE=1   # skip Terraform's online version check on every command
mkdir -p "$TF_PLUGIN_CACHE_DIR"
terraform() {
  # one working-data folder per stack, named after the stack directory (aws, azure, ha, ...)
  local dir; dir="$(basename "$PWD")"
  mkdir -p "$HOME/.tfdata/$dir"
  TF_DATA_DIR="$HOME/.tfdata/$dir" command terraform "$@"
}
