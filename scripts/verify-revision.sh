#!/usr/bin/env bash
set -euo pipefail

repository=${1:?Public Git repository required}
revision=${2:?Commit SHA required}
if [[ ! $repository =~ ^https://[A-Za-z0-9.-]+/[A-Za-z0-9._/-]+\.git$ || ! $revision =~ ^[0-9a-f]{40}$ ]]; then
  echo "Expected public HTTPS Git URL and full SHA" >&2
  exit 1
fi

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
git init -q "$scratch"
GIT_TERMINAL_PROMPT=0 GIT_CONFIG_GLOBAL=/dev/null git -c credential.helper= -C "$scratch" fetch --quiet --depth=1 "$repository" "$revision"
test "$(git -C "$scratch" rev-parse FETCH_HEAD)" = "$revision"
echo "Public commit $revision verified"
