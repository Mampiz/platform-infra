#!/usr/bin/env bash
# Proves that the platform works, not only that its pods are running. The same
# checks run on kind and on EKS.
# Usage: KUBE_CONTEXT=kind-platform scripts/verify-platform.sh
set -euo pipefail
cd "$(dirname "$0")" && source ./lib.sh

proxy() { k get --raw "/api/v1/namespaces/$1/services/$2/proxy/$3"; }

step "1. webapp-operator turns a WebApp into a running service"
answers() { proxy idp-apps hello:8080 "" 2>/dev/null | grep -q 'Welcome to nginx'; }
retry 120 answers || fail "hello does not answer"
pass "hello answers through the Service the operator created"
k -n idp-apps get hpa hello >/dev/null && pass "it has an autoscaler"
k -n idp-apps get pdb hello >/dev/null && pass "it has a disruption budget"

step "2. The IDP status API sees it"
listed() { proxy idp-system status-api:8081 api/webapps 2>/dev/null | grep -q '"hello"'; }
retry 60 listed || fail "status-api does not list hello"
pass "status-api lists hello"

step "3. llm-gateway answers, with the key from the secret store"
key="$(k -n llm-gateway get secret llm-gateway-credentials -o jsonpath='{.data.GATEWAY_API_KEYS}' | base64 -d | cut -d, -f1 | cut -d: -f2-)"
[ -n "${key}" ] || fail "the synced secret has no client key"
k -n llm-gateway port-forward svc/llm-gateway 18080:80 >/dev/null 2>&1 &
forward=$!
trap 'kill "${forward}" 2>/dev/null || true' EXIT
up() { curl -fsS -o /dev/null --max-time 2 http://127.0.0.1:18080/healthz 2>/dev/null; }
retry 30 up || fail "port-forward to llm-gateway did not open"
body='{"model":"mock-1","messages":[{"role":"user","content":"ping"}]}'
ask() { curl -s -o /dev/null -w '%{http_code}' --max-time 10 -H "Authorization: Bearer $1" -H 'Content-Type: application/json' -d "${body}" http://127.0.0.1:18080/v1/chat/completions; }
code="$(ask "${key}")"; [ "${code}" = 200 ] || fail "a valid key got HTTP ${code}"
pass "a valid key gets a completion"
code="$(ask wrong-key)"; [ "${code}" = 401 ] || fail "a wrong key got HTTP ${code}"
pass "a wrong key gets 401"

step "4. provenance-gate decides what runs in a governed namespace"
# A server-side dry run goes through admission and creates nothing.
pod() {
  k apply --dry-run=server -f - 2>&1 <<MANIFEST
apiVersion: v1
kind: Pod
metadata:
  name: provenance-check
  namespace: governed
  labels:
    app: signed-release
spec:
  containers:
    - name: main
      image: $1
MANIFEST
}
SIGNED=ghcr.io/mampiz/provenance-gate@sha256:e246c4c3d688d6f468368b8b5e996bdff3d4ba67722275038e8c50488c19c722
UNSIGNED=ghcr.io/mampiz/provenance-gate-unsigned@sha256:b8f49107dc80ba648e2389ce585f0f5bcb63126ea5b9123b1ec30982598f59b0
# failurePolicy is Ignore, so until the webhook answers everything is admitted.
# Wait for the refusal first: it can only come from the webhook.
refused() { pod "${UNSIGNED}" | grep -q 'denied the request'; }
retry 90 refused || { pod "${UNSIGNED}" >&2 || true; fail "an image without provenance was admitted"; }
pass "an image without provenance is refused"
admitted() { pod "${SIGNED}" | grep -q 'created (server dry run)'; }
retry 30 admitted || { pod "${SIGNED}" >&2 || true; fail "an image with valid provenance was refused"; }
pass "an image built by the trusted workflow is admitted"

step "5. Prometheus scrapes the platform"
query() { proxy monitoring monitoring-prometheus:9090 "api/v1/query?query=$1" 2>/dev/null; }
for job in llm-gateway webapp-operator-controller-manager-metrics-service argocd-application-controller-metrics; do
  scraped() { query "up%7Bjob%3D%22${job}%22%7D%3D%3D1" | grep -q '"value"'; }
  retry 120 scraped || { query up | tr '{' '\n' | grep -o '"job":"[^"]*"' | sort | uniq -c >&2; fail "${job} is not being scraped"; }
  pass "${job} is up"
done

echo
echo "platform verified on ${KUBE_CONTEXT}"
