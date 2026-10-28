#!/usr/bin/env bash
# Posle podpisany falosny GitHub push event pre dany tag na EventListener (port-forward na 8090).
# Pouzitie: ./tekton/triggers/send-push-event.sh v1.2.1
set -euo pipefail
TAG="${1:?pouzitie: $0 v1.2.1}"
TOKEN="$(kubectl get secret github-webhook-secret -n tasklist -o jsonpath='{.data.secretToken}' | base64 --decode)"
BODY="$(printf '{"ref":"refs/tags/%s","repository":{"ssh_url":"git@github.com:filipklein5/ONPK-Semestralka.git"}}' "$TAG")"
SIG="$(printf '%s' "$BODY" | openssl dgst -sha256 -hmac "$TOKEN" | sed 's/^.* //')"
curl -sS -i http://127.0.0.1:8090 \
  -H 'Content-Type: application/json' \
  -H 'X-GitHub-Event: push' \
  -H "X-Hub-Signature-256: sha256=${SIG}" \
  -d "$BODY"
