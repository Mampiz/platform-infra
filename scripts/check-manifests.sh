#!/usr/bin/env bash
# Renders what Argo CD will render and validates it against the Kubernetes and
# CRD schemas. Needs helm, kubectl and kubeconform, and no cluster.
set -euo pipefail
cd "$(dirname "$0")/.."

KUBE_VERSION="1.36.0"
CRD_SCHEMAS='https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'
CACHE="${HOME}/.cache/kubeconform"
mkdir -p "${CACHE}"

# WebApp and BuildIdentity have no published schema: their own repositories
# define them. The end-to-end run applies them to a real API server.
validate() {
  kubeconform -strict -summary -cache "${CACHE}" -kubernetes-version "${KUBE_VERSION}" \
    -schema-location default -schema-location "${CRD_SCHEMAS}" \
    -skip WebApp,BuildIdentity
}

for env in kind eks; do
  echo "platform (${env})"
  helm lint --quiet gitops/platform -f "gitops/platform/values-${env}.yaml"
  helm template platform gitops/platform -f "gitops/platform/values-${env}.yaml" | validate
done

for provider in aws fake; do
  echo "secret-store (${provider})"
  helm template secret-store gitops/components/secret-store --set "provider=${provider}" | validate
done

for file in gitops/components/*/kustomization.yaml; do
  dir="$(dirname "${file}")"
  echo "${dir}"
  kubectl kustomize "${dir}" | validate
done
