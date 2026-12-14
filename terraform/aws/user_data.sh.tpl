#!/bin/bash
# Runs once when the EC2 instance first boots. Log: /var/log/cloud-init-output.log
set -euxo pipefail

dnf install -y docker git
systemctl enable --now docker

git clone ${repo_url} /opt/callops
cd /opt/callops/app
docker build -t callops-lab:latest --build-arg APP_VERSION=$(git rev-parse --short HEAD) .
docker run -d --name callops --restart unless-stopped -p 8000:8000 callops-lab:latest
