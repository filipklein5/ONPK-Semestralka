#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
ref=${1:?Usage: publish-images.sh <git-ref> <new-semver> <dockerhub-user>}
tag=${2:?Missing release tag}
registry_user=${3:?Missing Docker Hub username}
if [[ ! $tag =~ ^(0|[1-9][0-9]*)[.](0|[1-9][0-9]*)[.](0|[1-9][0-9]*)(-[0-9A-Za-z]+([.-][0-9A-Za-z]+)*)?$ || ! $registry_user =~ ^[a-z0-9]+$ ]]; then
  echo "Expected a new SemVer tag and Docker Hub username." >&2
  exit 2
fi
if ! command -v jq >/dev/null; then echo "jq is required." >&2; exit 2; fi

commit=$(git -C "$root" rev-parse --verify --end-of-options "$ref^{commit}")
source=$(mktemp -d)
trap 'rm -rf "$source"' EXIT
git -C "$root" archive "$commit" backend frontend | tar -xf - -C "$source"

for component in backend frontend; do
  image="docker.io/$registry_user/tasklist-$component:$tag"
  if output=$(docker buildx imagetools inspect "$image" 2>&1); then
    echo "$image already exists. Choose a new tag." >&2
    exit 1
  fi
  case "$output" in
    *"not found"*|*"manifest unknown"*) ;;
    *) printf '%s\n' "$output" >&2; exit 1 ;;
  esac
done

for component in backend frontend; do
  image="docker.io/$registry_user/tasklist-$component:$tag"
  docker buildx build --platform linux/amd64,linux/arm64 \
    --build-arg "NPM_REGISTRY=${NPM_REGISTRY:-https://registry.npmjs.org}" \
    --label "org.opencontainers.image.revision=$commit" \
    --tag "$image" --push "$source/$component"
done

for component in backend frontend; do
  image="docker.io/$registry_user/tasklist-$component:$tag"
  manifest=$(docker buildx imagetools inspect "$image" --format '{{json .Manifest}}')
  digest=$(jq -er '
    .digest | select(test("^sha256:[a-f0-9]{64}$"))
  ' <<< "$manifest")
  jq -e 'any(.manifests[]; .platform.os == "linux" and .platform.architecture == "amd64")
         and any(.manifests[]; .platform.os == "linux" and .platform.architecture == "arm64")' \
    <<< "$manifest" >/dev/null
  printf '%s@%s\n' "$image" "$digest"
done
