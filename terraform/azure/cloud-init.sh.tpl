#!/bin/bash
set -euxo pipefail
apt-get update
apt-get install -y docker.io git
systemctl enable --now docker

git clone ${repo_url} /opt/callops
cd /opt/callops/app
docker build -t callops-lab:latest --build-arg APP_VERSION=$(git rev-parse --short HEAD) .
docker run -d --name callops --restart unless-stopped -p 8000:8000 callops-lab:latest
