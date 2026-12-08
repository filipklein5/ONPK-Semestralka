#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
profile=${1:-local}
case "$profile" in
  local)
    if [[ $# -gt 1 ]]; then echo "Usage: $0 local" >&2; exit 2; fi
    ;;
  aws)
    port=${2:?Usage: configure.sh aws <terraform ingress_node_port>}
    if [[ ! $port =~ ^[0-9]{5}$ ]] || (( port < 30000 || port > 32767 )); then
      echo "Invalid Ingress NodePort: $port" >&2
      exit 2
    fi
    helm upgrade --install traefik oci://ghcr.io/traefik/helm/traefik \
      --version 39.0.0 --namespace ingress-system --create-namespace \
      --values "$root/deploy/traefik.yaml" --set "ports.web.nodePort=$port" \
      --wait --timeout 5m
    ;;
  *) echo "Usage: $0 {local|aws <ingress-node-port>}" >&2; exit 2 ;;
esac

dir="$root/deploy/$profile"
kubectl create namespace tasklist --dry-run=client -o yaml | kubectl apply -f -
kubectl label namespace tasklist app.kubernetes.io/part-of=tasklist \
  "tasklist.onpk/environment=$profile" --overwrite
kubectl create configmap tasklist-deploy-config -n tasklist \
  --from-file=frontend.yaml="$root/deploy/frontend-image.yaml" \
  --from-file=backend.yaml="$root/deploy/backend-image.yaml" \
  --from-file=mongodb.yaml="$dir/mongodb.yaml" \
  --from-file=frontend-profile.yaml="$dir/frontend.yaml" \
  --from-file=backend-profile.yaml="$dir/backend.yaml" \
  --from-file=frontend-port="$dir/frontend-port" \
  --from-file=mongo-port="$dir/mongo-port" --dry-run=client -o yaml |
  kubectl label --local -f - app.kubernetes.io/part-of=tasklist reconcile.fluxcd.io/watch=Enabled \
    "tasklist.onpk/environment=$profile" -o yaml | kubectl apply -f -
