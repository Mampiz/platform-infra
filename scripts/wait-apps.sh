#!/usr/bin/env bash
# Waits until every Argo CD Application is Synced and Healthy.
# Usage: KUBE_CONTEXT=kind-platform TIMEOUT=900 scripts/wait-apps.sh
set -euo pipefail
cd "$(dirname "$0")" && source ./lib.sh

# The root app plus one per file in gitops/platform/templates (external-secrets
# holds two). Counting them avoids calling it done while waves are missing.
EXPECTED="${EXPECTED:-11}"
TIMEOUT="${TIMEOUT:-900}"

list() {
  k -n argocd get applications -o \
    jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.sync.status}{" "}{.status.health.status}{"\n"}{end}' 2>/dev/null || true
}

previous=""
while :; do
  current="$(list)"
  if [ "${current}" != "${previous}" ]; then
    printf '%4ss\n%s\n' "${SECONDS}" "$(sed 's/^/      /' <<<"${current}" | column -t)"
    previous="${current}"
  fi
  if [ "$(grep -c ' Synced Healthy$' <<<"${current}" || true)" -ge "${EXPECTED}" ]; then
    printf 'all %s applications are Synced and Healthy after %ss\n' "${EXPECTED}" "${SECONDS}"
    exit 0
  fi
  if [ "${SECONDS}" -ge "${TIMEOUT}" ]; then
    echo "timed out after ${TIMEOUT}s" >&2
    k -n argocd get applications -o \
      jsonpath='{range .items[*]}{.metadata.name}{": "}{.status.operationState.message}{" "}{.status.conditions[*].message}{"\n"}{end}' >&2
    exit 1
  fi
  sleep 5
done
