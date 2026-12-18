#!/usr/bin/env bash
# Scaffold a new customer for the deployment toolkit: dev/staging/prod tfvars + S3 backend files.
# Usage: scripts/new_customer.sh <customer> <second-octet> <admin-cidr> [region]
#   e.g. scripts/new_customer.sh acme 40 203.0.113.10/32
#   -> toolkit/customers/acme/{dev,staging,prod}.tfvars  VPCs 10.40.0.0/16, 10.41.0.0/16, 10.42.0.0/16
# Then: open a pull request. CI plans all three environments; merging applies dev, staging and prod
# in order, each behind its GitHub environment approval (docs/toolkit/new-customer.md).
set -euo pipefail
CUST=${1:?customer id}; OCT=${2:?second octet for dev, e.g. 40}; ADMIN=${3:?admin CIDR}; REGION=${4:-us-east-1}
BUCKET=${TF_STATE_BUCKET:-callops-tfstate-774683226011}
[[ $CUST =~ ^[a-z][a-z0-9-]{1,20}$ ]] || { echo "customer: lowercase letters, digits, dashes" >&2; exit 2; }
(( OCT >= 32 && OCT <= 250 )) || { echo "second octet 32-250 (10.20/10.30 are the lab)" >&2; exit 2; }
DIR="$(cd "$(dirname "$0")/.." && pwd)/toolkit/customers/$CUST"
[[ -e $DIR ]] && { echo "$DIR exists" >&2; exit 1; }
mkdir -p "$DIR"
i=0
for ENV in dev staging prod; do
  case $ENV in dev) TYPE=t3.micro; REF=main;; staging) TYPE=t3.small; REF=v1.0.0;; prod) TYPE=t3.small; REF=v1.0.0;; esac
  cat > "$DIR/$ENV.tfvars" <<EOF
customer      = "$CUST"
environment   = "$ENV"
region        = "$REGION"
vpc_cidr      = "10.$((OCT + i)).0.0/16"
instance_type = "$TYPE"
admin_cidrs   = ["$ADMIN"]
app_ref       = "$REF" # dev follows main; staging/prod pin a release tag
EOF
  cat > "$DIR/backend-$ENV.hcl" <<EOF
bucket = "$BUCKET"
key    = "customers/$CUST/$ENV.tfstate"
region = "us-east-1"
EOF
  i=$((i + 1))
done
echo "created $DIR:"; ls "$DIR"
