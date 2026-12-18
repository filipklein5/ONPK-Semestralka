#!/bin/sh
set -eu

root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
config=${1:?Usage: deploy.sh <config-directory> [image-repository-prefix image-tag]}
repository=${2:-}
tag=${3:-}
backend_digest=${4:-}
frontend_digest=${5:-}
if [ -n "$backend_digest$frontend_digest" ]; then
  for digest in "$backend_digest" "$frontend_digest"; do
    printf '%s\n' "$digest" | grep -Eq '^sha256:[a-f0-9]{64}$' || { echo "Invalid image digest" >&2; exit 2; }
  done
  test -n "$tag"
fi
if { [ -n "$repository" ] && [ -z "$tag" ]; } || { [ -z "$repository" ] && [ -n "$tag" ]; }; then
  echo "Pass both the image repository prefix and tag, or neither." >&2
  exit 2
fi
mongo_port=$(cat "$config/mongo-port")
frontend_port=$(cat "$config/frontend-port")

deploy() {
  chart="tasklist-$1"
  shift
  helm upgrade --install "$chart" "$root/charts/$chart" --namespace tasklist \
    --wait --timeout 5m "$@"
}

deploy mongodb -f "$config/mongodb.yaml" --set "service.port=$mongo_port"

for component in backend frontend; do
  set -- -f "$config/$component.yaml" -f "$config/$component-profile.yaml"
  if [ "$component" = backend ]; then
    set -- "$@" --set "mongo.servicePort=$mongo_port"
    digest=$backend_digest
  else
    set -- "$@" --set "service.port=$frontend_port"
    digest=$frontend_digest
  fi
  if [ -n "$tag" ]; then
    set -- "$@" --set-string "image.repository=$repository/tasklist-$component,image.tag=$tag,image.digest=$digest"
  fi
  deploy "$component" "$@"
done
