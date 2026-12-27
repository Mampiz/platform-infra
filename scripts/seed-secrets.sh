#!/usr/bin/env bash
# Writes the workload secrets to Secrets Manager, outside Terraform, so no value
# reaches the state (ADR 0003). Nothing is printed. Called by scripts/aws.sh up.
#
# With no arguments it needs nothing from you: the gateway gets a random client
# key and answers from its mock provider. To use real keys, put them in files
# only you can read (chmod 600) under ~/.config/platform-infra/:
#   openai-api-key, anthropic-api-key, github-token
set -euo pipefail
CONFIG="${PLATFORM_INFRA_CONFIG:-${HOME}/.config/platform-infra}"

value() {
  local file="${CONFIG}/$1"
  [ -f "${file}" ] || { printf '%s' "$2"; return; }
  [ "$(stat -c %a "${file}")" = 600 ] || { echo "error: ${file} must be chmod 600" >&2; exit 1; }
  tr -d '\r\n' <"${file}"
}

# The payload goes through a file only this user can read, never through the
# command line, which any process on the machine can see.
umask 077
payload="$(mktemp)"
trap 'rm -f "${payload}"' EXIT

put() {
  aws secretsmanager put-secret-value --secret-id "$1" --secret-string "file://${payload}" >/dev/null
  echo "  $1: written"
}

openai="$(value openai-api-key '')"
anthropic="$(value anthropic-api-key '')"
client="$(od -An -N24 -tx1 /dev/urandom | tr -d ' \n')"
printf '{"OPENAI_API_KEY":"%s","ANTHROPIC_API_KEY":"%s","GATEWAY_API_KEYS":"platform:%s"}' \
  "${openai}" "${anthropic}" "${client}" >"${payload}"
put platform-dev/llm-gateway

github="$(value github-token 'not-configured')"
printf '{"token":"%s"}' "${github}" >"${payload}"
put platform-dev/scaffolder
