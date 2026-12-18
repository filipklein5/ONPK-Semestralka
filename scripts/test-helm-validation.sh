#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT

reject() {
  local chart=$1 parameter=$2 expected=$3
  if helm template "$(basename "$chart")" "$chart" --set "$parameter" > "$scratch/output" 2>&1; then
    echo "Unexpected acceptance of $parameter in $chart" >&2
    exit 1
  fi
  if ! grep -Fq "$expected" "$scratch/output" && ! grep -Fq "/${expected//./\/}" "$scratch/output"; then
    echo "Unexpected validation error for $parameter in $chart" >&2
    cat "$scratch/output" >&2
    exit 1
  fi
  echo "Rejected $chart: $parameter"
}

for component in mongodb backend frontend; do
  chart="charts/tasklist-$component"
  for profile in local aws; do
    values=(-f "deploy/$profile/$component.yaml")
    case "$component" in
      mongodb)
        values+=(--set "service.port=$(cat "deploy/$profile/mongo-port")")
        ;;
      backend)
        values+=(-f deploy/backend-image.yaml --set "mongo.servicePort=$(cat "deploy/$profile/mongo-port")")
        ;;
      frontend)
        values+=(-f deploy/frontend-image.yaml --set "service.port=$(cat "deploy/$profile/frontend-port")")
        ;;
    esac
    helm lint "$chart" "${values[@]}"
    helm template "tasklist-$component" "$chart" "${values[@]}" > /dev/null
  done
  reject "$chart" resources.limits.cpu=banana resources.limits.cpu
  reject "$chart" resources.requests.memory=banana resources.requests.memory
  reject "$chart" resources.limits.typo=1 resources.limits
  reject "$chart" image.repository=bad:tag image.repository
  reject "$chart" image.digest=wrong image.digest
  reject "$chart" image.tag=latest image.tag
  reject "$chart" startupProbe.periodSeconds=0 startupProbe
  reject "$chart" readinessProbe.timeoutSeconds=0 readinessProbe
  reject "$chart" livenessProbe.typo=1 livenessProbe
  reject "$chart" service.port=65536 service.port
  reject "$chart" environment=invalid environment
done
reject charts/tasklist-frontend service.nodePort=29999 service.nodePort
reject charts/tasklist-frontend ingress.host=invalid_host ingress.host
reject charts/tasklist-frontend config.port=0 config.port
reject charts/tasklist-backend replicaCount=0 replicaCount
reject charts/tasklist-mongodb image.tag=8 image.tag
for component in backend frontend; do
  reject "charts/tasklist-$component" image.tag=01.2.3 image.tag
  reject "charts/tasklist-$component" image.tag=1.2.3-.. image.tag
done
