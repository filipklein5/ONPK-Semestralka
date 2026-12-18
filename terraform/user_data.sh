#!/bin/bash
set -euo pipefail
exec > /var/log/onpk-bootstrap.log 2>&1
ln -sf /var/log/onpk-bootstrap.log /var/log/user-data.log
rm -f /var/lib/onpk-bootstrap-complete
step="install tools"
trap 'echo "Bootstrap failed at step: $step" >&2' ERR

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y docker.io conntrack curl git ca-certificates python3 openssl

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

step="start Minikube"
cd /home/ubuntu
sudo -u ubuntu -H minikube start --driver=docker --cpus=2 --memory=2800 \
  --kubernetes-version="$KUBERNETES_VERSION" \
  --ports=${node_port}:${node_port} --listen-address=0.0.0.0

step="wait for Kubernetes"
sudo -u ubuntu -H kubectl wait --for=condition=Ready node --all --timeout=5m
touch /home/ubuntu/READY

%{ if deploy_application ~}
step="clone public revision"
sudo -u ubuntu -H git init /home/ubuntu/ONPK-Semestralka
sudo -u ubuntu -H git -C /home/ubuntu/ONPK-Semestralka fetch --depth=1 '${git_repository}' '${git_revision}'
sudo -u ubuntu -H git -C /home/ubuntu/ONPK-Semestralka checkout --detach FETCH_HEAD
test "$(sudo -u ubuntu -H git -C /home/ubuntu/ONPK-Semestralka rev-parse HEAD)" = '${git_revision}'

cd /home/ubuntu/ONPK-Semestralka
step="install TaskList"
sudo -u ubuntu -H ./scripts/install.sh aws '${node_port}'
step="verify TaskList"
sudo -u ubuntu -H ./scripts/verify-deployment.sh cluster 'http://127.0.0.1:${node_port}'
printf '%s\n' '${git_revision}' > /var/lib/onpk-bootstrap-complete
echo "TaskList bootstrap completed"
%{ endif ~}
