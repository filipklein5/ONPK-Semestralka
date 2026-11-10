#!/bin/bash
# Spustí sa raz, pri prvom štarte inštancie (ako root). Log: /var/log/user-data.log
exec > /var/log/user-data.log 2>&1
set -eux

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io conntrack curl

systemctl enable --now docker
usermod -aG docker ubuntu

# kubectl, minikube, Helm (amd64)
KVER=$(curl -fsSL https://dl.k8s.io/release/stable.txt)
curl -fsSLo /usr/local/bin/kubectl "https://dl.k8s.io/release/$KVER/bin/linux/amd64/kubectl"
curl -fsSLo /usr/local/bin/minikube https://storage.googleapis.com/minikube/releases/latest/minikube-linux-amd64
chmod +x /usr/local/bin/kubectl /usr/local/bin/minikube
curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

# minikube s docker driverom beží vo vlastnom kontajneri, takže NodePort nie je
# dostupný z rozhrania inštancie. --ports ho publikuje na hostiteľa a
# --listen-address=0.0.0.0 ho sprístupní aj zvonku (obmedzuje ho Security Group).
sudo -u ubuntu -H minikube start --driver=docker --cpus=2 \
  --ports=${node_port}:${node_port} --listen-address=0.0.0.0

touch /home/ubuntu/READY
