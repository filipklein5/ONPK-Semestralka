#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
revision=$(git -C "$root" rev-parse HEAD)
terraform -chdir="$root/terraform" init
terraform -chdir="$root/terraform" apply \
  -var "git_revision=$revision" -var deploy_application=true "$@"
url=$(terraform -chdir="$root/terraform" output -raw app_url)
"$root/scripts/verify-deployment.sh" public "$url"
printf 'TaskList: %s\n' "$url"
