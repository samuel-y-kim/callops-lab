#!/bin/bash
# Blue/green (M4): like ../aws/user_data.sh.tpl, but builds a pinned git ref so blue and green run different versions.
set -euxo pipefail
dnf install -y docker git
systemctl enable --now docker
git clone ${repo_url} /opt/callops
cd /opt/callops
%{ if ref != "" ~}
git checkout ${ref}
%{ endif ~}
cd app
docker build -t callops-lab:${color} --build-arg APP_VERSION=$(git rev-parse --short HEAD)-${color} .
docker run -d --name callops --restart unless-stopped -p 8000:8000 callops-lab:${color}
