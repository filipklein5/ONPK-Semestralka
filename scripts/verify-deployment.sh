#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
mode=${1:?Usage: verify-deployment.sh cluster-or-public URL}
url=${2:?Application URL required}
case "$mode" in
  cluster)
    kubectl wait --for=condition=Ready node --all --timeout=5m
    if kubectl -n tasklist get ingress tasklist-frontend >/dev/null 2>&1; then
      kubectl -n ingress-system rollout status deployment/traefik --timeout=5m
    fi
    for component in mongodb backend frontend; do
      kubectl -n tasklist rollout status "deployment/tasklist-$component" --timeout=5m
      helm test "tasklist-$component" -n tasklist --timeout 3m
    done
    ;;
  public) ;;
  *) echo "Use cluster or public mode" >&2; exit 2 ;;
esac
python3 "$root/scripts/verify-deployment.py" "$root" "$url" "${VERIFY_TIMEOUT:-900}"
