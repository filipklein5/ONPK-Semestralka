#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
profile=${1:-local}
if [[ "$profile" == aws && $# -ne 2 || "$profile" == local && $# -gt 1 ]]; then
  echo "Usage: $0 {local|aws <ingress-node-port>}" >&2
  exit 2
fi
"$root/scripts/configure.sh" "$@"
config=$(mktemp -d)
trap 'rm -rf "$config"' EXIT
cp "$root/deploy/frontend-image.yaml" "$config/frontend.yaml"
cp "$root/deploy/backend-image.yaml" "$config/backend.yaml"
cp "$root/deploy/$profile/frontend.yaml" "$config/frontend-profile.yaml"
cp "$root/deploy/$profile/backend.yaml" "$config/backend-profile.yaml"
cp "$root/deploy/$profile/"{mongodb.yaml,mongo-port,frontend-port} "$config/"
"$root/scripts/deploy.sh" "$config"
