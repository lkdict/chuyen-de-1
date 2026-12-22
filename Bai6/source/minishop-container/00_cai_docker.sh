#!/usr/bin/env bash
# Cai Docker va Docker Compose tu kho Ubuntu (Ubuntu Server 24.04) cho may ao lab.
# Chay mot lan, khi may ao con ket noi Internet (Default Switch / NAT).
set -euo pipefail
sudo apt-get update
sudo apt-get install -y docker.io docker-compose-v2
sudo usermod -aG docker "$USER"
echo "Da cai xong. Dang xuat roi dang nhap lai (hoac chay: newgrp docker) de dung docker khong can sudo."
docker --version || true
