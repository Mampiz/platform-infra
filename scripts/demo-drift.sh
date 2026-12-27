#!/usr/bin/env bash
# Changes the cluster by hand, twice, and times how long the change survives.
# Usage: KUBE_CONTEXT=kind-platform scripts/demo-drift.sh
set -euo pipefail
cd "$(dirname "$0")" && source ./lib.sh

# drift NAMESPACE DEPLOYMENT JSONPATH EXPECTED DESCRIPTION
wait_healed() {
  local ns="$1" deploy="$2" path="$3" expected="$4" what="$5" start
  start="$(date +%s%3N)"
  healed() { [ "$(k -n "${ns}" get deploy "${deploy}" -o jsonpath="${path}")" = "${expected}" ]; }
  local deadline=$((SECONDS + 180))
  until healed; do
    [ "${SECONDS}" -lt "${deadline}" ] || fail "${what} was not reverted in 180s"
    sleep 0.5
  done
  pass "$(awk -v a="${start}" -v b="$(date +%s%3N)" -v w="${what}" 'BEGIN { printf "%s reverted after %.1fs", w, (b - a) / 1000 }')"
}

step "1. Something Argo CD owns: scale status-api from 1 to 3"
k -n idp-system scale deploy/status-api --replicas=3
[ "$(k -n idp-system get deploy status-api -o jsonpath='{.metadata.generation}')" -gt 1 ] || fail "the change was not applied"
wait_healed idp-system status-api '{.spec.replicas}' 1 "Argo CD: replicas"

step "2. Something the operator owns: change the image of hello"
want="$(k -n idp-apps get webapp hello -o jsonpath='{.spec.image}')"
container="$(k -n idp-apps get deploy hello-deployment -o jsonpath='{.spec.template.spec.containers[0].name}')"
k -n idp-apps set image deploy/hello-deployment "${container}=nginxinc/nginx-unprivileged:1.26-alpine"
wait_healed idp-apps hello-deployment '{.spec.template.spec.containers[0].image}' "${want}" "webapp-operator: image"

cat <<'NOTE'

Argo CD never saw the second change: the Deployment is not in Git, the WebApp
is. Each object is healed by whoever owns it. Anything Terraform owns (a subnet,
a role) is healed by nobody: it only shows up in the next plan.
NOTE
