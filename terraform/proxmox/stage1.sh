#!/bin/bash
# Stage 1 (cloud-init, first boot): hostname, hosts entry, Proxmox VE 9 repo + kernel, then reboot.
set -euxo pipefail
exec > /var/log/pve-stage1.log 2>&1
export DEBIAN_FRONTEND=noninteractive
# Debian 13 images pull in grub-pc on full-upgrade; with no BIOS boot disk its postinst asks for an install device and fails
echo "grub-pc grub-pc/install_devices_empty boolean true" | debconf-set-selections
hostnamectl set-hostname pve01
# Proxmox needs the hostname to resolve to the real IP, and cloud-init must not rewrite it
cat > /etc/cloud/cloud.cfg.d/99-pve.cfg <<CFG
manage_etc_hosts: false
preserve_hostname: true
CFG
sed -i '/pve01/d;/127.0.1.1/d' /etc/hosts
echo "10.30.5.20 pve01.callops.lab pve01" >> /etc/hosts
mkdir -p /usr/share/keyrings
wget -q https://enterprise.proxmox.com/debian/proxmox-archive-keyring-trixie.gpg -O /usr/share/keyrings/proxmox-archive-keyring.gpg
cat > /etc/apt/sources.list.d/pve-install-repo.sources <<SRC
Types: deb
URIs: http://download.proxmox.com/debian/pve
Suites: trixie
Components: pve-no-subscription
Signed-By: /usr/share/keyrings/proxmox-archive-keyring.gpg
SRC
apt-get update
apt-get -y full-upgrade
apt-get -y install proxmox-default-kernel
touch /var/lib/pve-stage1.done
shutdown -r +1 "Proxmox kernel installed"
