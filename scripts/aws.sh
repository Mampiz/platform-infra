#!/usr/bin/env bash
# Everything that touches the real AWS account, in one place. A person runs it:
# agents working in this repository are not allowed to (docs/agent-guardrails.md).
#
#   scripts/aws.sh bootstrap   once per account: state bucket, budget, CI role
#   scripts/aws.sh up          network, EKS and Argo CD, then waits for the apps
#   scripts/aws.sh verify      the same checks that run on kind
#   scripts/aws.sh scale       250 WebApps at once on the real cluster
#   scripts/aws.sh drift       change the VPC by hand, find it with a plan, undo it
#   scripts/aws.sh down        destroys what `up` created, then looks for leftovers
#   scripts/aws.sh leftovers   lists anything that still bills
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

export AWS_REGION="${AWS_REGION:-eu-west-1}"
export AWS_PROFILE="${AWS_PROFILE:-platform-infra}"
export AWS_PAGER=""
CLUSTER="platform-dev"
CONTEXT="platform-dev"
REPO="Mampiz/platform-infra"
NODE_VCPUS=4      # two t3.large
HOURLY_USD="0.34" # docs/COST.md

say() { printf '\n== %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

preflight() {
  [ -z "${AWS_ENDPOINT_URL:-}" ] || die "AWS_ENDPOINT_URL is set, so this shell points at the emulator. Open a new one."
  for tool in aws terraform kubectl curl; do
    command -v "${tool}" >/dev/null || die "${tool} is not installed"
  done
  ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null)" \
    || die "no AWS session. Run: aws login --profile platform-infra-login"
  export TF_VAR_region="${AWS_REGION}"
  export TF_VAR_state_bucket_name="platform-infra-tfstate-${ACCOUNT_ID}"
}

# init DIRECTORY: use the real state bucket, whatever was configured before.
init() {
  terraform -chdir="${ROOT}/$1" init -input=false -reconfigure \
    -backend-config="bucket=${TF_VAR_state_bucket_name}" \
    -backend-config="region=${AWS_REGION}" >/dev/null
}

require_budget() {
  aws budgets describe-budget --account-id "${ACCOUNT_ID}" --budget-name platform-infra-monthly >/dev/null 2>&1 \
    || die "there is no budget alert in this account. Run: scripts/aws.sh bootstrap"
}

# A new account may run 5 vCPUs. Finding out here is better than ten minutes
# into the creation of a node group.
require_quota() {
  local quota
  quota="$(aws service-quotas get-service-quota --service-code ec2 --quota-code L-1216C47A --query Quota.Value --output text)"
  awk -v q="${quota}" -v n="${NODE_VCPUS}" 'BEGIN { exit !(q >= n) }' \
    || die "this account may run ${quota} vCPUs and the nodes need ${NODE_VCPUS}. Ask for more: aws service-quotas request-service-quota-increase --service-code ec2 --quota-code L-1216C47A --desired-value 16"
}

# Argo CD reads this repository from inside the cluster, without a credential.
require_public_repo() {
  [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "https://api.github.com/repos/${REPO}")" = 200 ] \
    || die "github.com/${REPO} is private, so Argo CD could not read it. Make it public first: gh repo edit ${REPO} --visibility public --accept-visibility-change-consequences"
}

# The Kubernetes API only accepts the address this script runs from.
allow_my_address() {
  local ip
  ip="$(curl -fsS --max-time 10 https://checkip.amazonaws.com)"
  [[ "${ip}" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "could not find the public IPv4 address of this machine"
  export TF_VAR_eks_public_access_cidrs="[\"${ip}/32\"]"
}

bootstrap() {
  preflight
  if [ -z "${TF_VAR_alert_email:-}" ]; then
    read -rp "Address for the budget alerts: " TF_VAR_alert_email
    export TF_VAR_alert_email
  fi
  say "State bucket and budget alert (about 0 USD per month)"
  # A bucket cannot hold the state of the configuration that creates it, so this
  # one stays on this machine. Keep infra/bootstrap/terraform.tfstate.
  terraform -chdir="${ROOT}/infra/bootstrap" init -input=false >/dev/null
  terraform -chdir="${ROOT}/infra/bootstrap" apply

  say "GitHub identity provider and read-only CI role (free)"
  init infra/account
  terraform -chdir="${ROOT}/infra/account" apply

  local role
  role="$(terraform -chdir="${ROOT}/infra/account" output -raw ci_plan_role_arn)"
  if command -v gh >/dev/null && gh auth status >/dev/null 2>&1; then
    gh variable set AWS_PLAN_ROLE_ARN --repo "${REPO}" --body "${role}"
    gh variable set TF_STATE_BUCKET --repo "${REPO}" --body "${TF_VAR_state_bucket_name}"
    echo "pull requests now get a terraform plan"
  else
    echo "set these repository variables: AWS_PLAN_ROLE_ARN=${role} TF_STATE_BUCKET=${TF_VAR_state_bucket_name}"
  fi
}

up() {
  preflight
  require_budget
  require_quota
  require_public_repo
  allow_my_address

  say "Network, cluster and roles (about ${HOURLY_USD} USD per hour from here on)"
  init infra/envs/dev
  terraform -chdir="${ROOT}/infra/envs/dev" apply

  say "Secret values"
  "${ROOT}/scripts/seed-secrets.sh"

  say "Argo CD"
  aws eks update-kubeconfig --name "${CLUSTER}" --alias "${CONTEXT}" >/dev/null
  init infra/envs/dev-argocd
  # Inside the cluster that was just approved, so it does not ask again.
  terraform -chdir="${ROOT}/infra/envs/dev-argocd" apply -auto-approve

  KUBE_CONTEXT="${CONTEXT}" "${ROOT}/scripts/wait-apps.sh"
  echo
  echo "The platform is up and bills about ${HOURLY_USD} USD per hour. Finish with: make down"
}

verify() {
  preflight
  KUBE_CONTEXT="${CONTEXT}" "${ROOT}/scripts/verify-platform.sh"
  KUBE_CONTEXT="${CONTEXT}" "${ROOT}/scripts/demo-drift.sh"
}

scale() {
  preflight
  KUBE_CONTEXT="${CONTEXT}" "${ROOT}/scripts/scale-test.sh" 250
}

drift() {
  preflight
  allow_my_address
  init infra/envs/dev
  local vpc status=0
  vpc="$(aws ec2 describe-vpcs --filters Name=tag:Name,Values="${CLUSTER}" --query 'Vpcs[0].VpcId' --output text)"
  [ "${vpc}" != None ] || die "there is no VPC to change. Run: make up"

  say "Someone renames the VPC in the console"
  aws ec2 create-tags --resources "${vpc}" --tags Key=Name,Value=changed-by-hand
  echo "nothing reacts: no process is watching what Terraform owns"

  say "The next plan finds it"
  terraform -chdir="${ROOT}/infra/envs/dev" plan -input=false -detailed-exitcode || status=$?
  aws ec2 create-tags --resources "${vpc}" --tags Key=Name,Value="${CLUSTER}"
  echo "name restored"
  [ "${status}" = 2 ] || die "expected exit code 2 (changes found), got ${status}"
  echo "exit code 2: this is what a scheduled drift check fails on"
}

leftovers() {
  preflight
  say "Looking for anything that still bills in ${AWS_REGION}"
  local found=0
  report() { [ -z "$2" ] || [ "$2" = None ] || { printf '  STILL THERE  %s: %s\n' "$1" "$2"; found=1; }; }
  report "EKS cluster" "$(aws eks list-clusters --query 'clusters[]' --output text)"
  report "NAT gateway" "$(aws ec2 describe-nat-gateways --filter Name=state,Values=pending,available,deleting --query 'NatGateways[].NatGatewayId' --output text)"
  report "instance" "$(aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations[].Instances[].InstanceId' --output text)"
  report "volume" "$(aws ec2 describe-volumes --query 'Volumes[].VolumeId' --output text)"
  report "elastic IP" "$(aws ec2 describe-addresses --query 'Addresses[].PublicIp' --output text)"
  report "load balancer" "$(aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName' --output text)"
  report "secret" "$(aws secretsmanager list-secrets --query 'SecretList[].Name' --output text)"
  [ "${found}" = 0 ] || die "something is left. Run make down again, or delete it in the console"
  echo "  nothing. The state bucket stays, and costs less than 0.01 USD per month"
}

down() {
  preflight
  allow_my_address
  say "Argo CD"
  if aws eks describe-cluster --name "${CLUSTER}" >/dev/null 2>&1; then
    init infra/envs/dev-argocd
    # The cluster goes next, so nothing is lost if this fails halfway.
    terraform -chdir="${ROOT}/infra/envs/dev-argocd" destroy -auto-approve || echo "continuing: the cluster is about to go"
  fi

  say "Network, cluster and roles"
  init infra/envs/dev
  terraform -chdir="${ROOT}/infra/envs/dev" destroy
  leftovers
}

case "${1:-}" in
  bootstrap | up | verify | scale | drift | down | leftovers) "$1" ;;
  *) sed -n '2,13s/^# \{0,1\}//p' "$0"; exit 2 ;;
esac
