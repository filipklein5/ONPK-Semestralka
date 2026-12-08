#!/bin/bash
set -euo pipefail
exec > /var/log/user-data.log 2>&1

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io conntrack curl git ca-certificates

systemctl enable --now docker
usermod -aG docker ubuntu

KUBERNETES_VERSION=v1.34.3
MINIKUBE_VERSION=v1.39.0
HELM_VERSION=v3.19.2
downloads=$(mktemp -d)
trap 'rm -rf "$downloads"' EXIT
cd "$downloads"

download_verified() {
  local url=$1 file=$2 checksum_url=$3
  curl -fsSLo "$file" "$url"
  curl -fsSLo "$file.sha256" "$checksum_url"
  printf '%s  %s\n' "$(awk 'NR == 1 {print $1}' "$file.sha256")" "$file" | sha256sum -c -
}

kubectl_url="https://dl.k8s.io/release/$KUBERNETES_VERSION/bin/linux/amd64/kubectl"
download_verified "$kubectl_url" kubectl "$kubectl_url.sha256"
install -m 0755 kubectl /usr/local/bin/kubectl

minikube_url="https://storage.googleapis.com/minikube/releases/$MINIKUBE_VERSION/minikube-linux-amd64"
download_verified "$minikube_url" minikube "$minikube_url.sha256"
install -m 0755 minikube /usr/local/bin/minikube

helm_url="https://get.helm.sh/helm-$HELM_VERSION-linux-amd64.tar.gz"
download_verified "$helm_url" helm.tar.gz "$helm_url.sha256sum"
tar -xzf helm.tar.gz
install -m 0755 linux-amd64/helm /usr/local/bin/helm

cd /home/ubuntu
sudo -u ubuntu -H minikube start --driver=docker --cpus=2 --memory=2800 \
  --kubernetes-version="$KUBERNETES_VERSION" \
  --ports=${node_port}:${node_port} --listen-address=0.0.0.0

touch /home/ubuntu/READY
