#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
mode=${1:-tekton}
case "$mode" in
  flux)
    kubectl apply --server-side -f https://github.com/fluxcd/flux2/releases/download/v2.7.5/install.yaml
    for component in source-controller kustomize-controller helm-controller; do
      kubectl rollout status -n flux-system "deployment/$component" --timeout=5m
    done
    branch=${FLUX_GIT_BRANCH:-main}
    git check-ref-format --branch "$branch" >/dev/null
    FLUX_GIT_BRANCH="$branch" awk '
      /^    branch: main$/ { printf "    branch: \"%s\"\n", ENVIRON["FLUX_GIT_BRANCH"]; next }
      { print }
    ' "$root/flux/00-source.yaml" | kubectl apply -f -
    ;;
  tekton|triggers)
    upstream=https://infra.tekton.dev/tekton-releases
    kubectl apply --server-side -f "$upstream/pipeline/previous/v1.17.1/release.yaml"
    kubectl rollout status -n tekton-pipelines deployment/tekton-pipelines-webhook --timeout=5m
    catalog=https://raw.githubusercontent.com/tektoncd/catalog/112374ce1262b133a77300bd8133445722605e04/task
    kubectl apply -n tasklist -f "$catalog/git-clone/0.9/git-clone.yaml" -f "$catalog/buildah/0.9/buildah.yaml"
    kubectl apply -f "$root/tekton/00-rbac.yaml" \
      -f "$root/tekton/05-check-image-tags.yaml" -f "$root/tekton/10-pipeline-cicd.yaml" -f "$root/tekton/20-pipeline-gitops.yaml"

    if [[ "$mode" == triggers ]]; then
      kubectl apply --server-side -f "$upstream/triggers/previous/v0.34.0/release.yaml"
      kubectl apply --server-side -f "$upstream/triggers/previous/v0.34.0/interceptors.yaml"
      kubectl rollout status -n tekton-pipelines deployment/tekton-triggers-webhook --timeout=5m
      kubectl rollout status -n tekton-pipelines deployment/tekton-triggers-core-interceptors --timeout=5m
      kubectl apply -f "$root/tekton/triggers/rbac.yaml" -f "$root/tekton/triggers/eventlistener.yaml"
    fi
    ;;
  *) echo "Usage: $0 {tekton|triggers|flux}" >&2; exit 2 ;;
esac
