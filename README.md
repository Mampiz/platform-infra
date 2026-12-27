# platform-infra

[![checks](https://github.com/Mampiz/platform-infra/actions/workflows/checks.yml/badge.svg)](https://github.com/Mampiz/platform-infra/actions/workflows/checks.yml)
[![platform-e2e](https://github.com/Mampiz/platform-infra/actions/workflows/platform-e2e.yml/badge.svg)](https://github.com/Mampiz/platform-infra/actions/workflows/platform-e2e.yml)
![terraform](https://img.shields.io/badge/terraform-1.17-7B42BC)
![kubernetes](https://img.shields.io/badge/kubernetes-1.36-326CE5)
[![licence](https://img.shields.io/badge/licence-MIT-green)](LICENSE)

An internal platform for AI workloads on Kubernetes, from an empty AWS account to running services. Terraform builds the network, an EKS cluster and Argo CD. Argo CD builds everything else from this repository.

<p align="center">
  <img src="docs/assets/bootstrap.gif" alt="Argo CD brings up ten components in six waves on an empty cluster" width="720">
</p>

<p align="center"><em>An empty cluster after one <code>terraform apply</code>. Recorded from a CI run: the seconds are real, the waits are shortened.</em></p>

> **Status.** The whole platform is built and checked on `kind` in CI, from nothing, on every change. The AWS side is written and tested with mocks, and has not been applied to a real account yet.

## What runs on it

| Component | What it does here |
|---|---|
| [webapp-operator](https://github.com/Mampiz/webapp-operator) | Turns a ten-line `WebApp` into a Deployment, a Service, an autoscaler and a disruption budget |
| [llm-gateway](https://github.com/Mampiz/llm-gateway) | One API in front of several LLM providers, with rate limits, failover and a cache in Redis |
| [idp-backstage](https://github.com/Mampiz/idp-backstage) services | Create a new service from a template and report the status of the ones running |
| [provenance-gate](https://github.com/Mampiz/provenance-gate) | Refuses images that were not built by the expected workflow |
| external-secrets | Brings secrets from AWS Secrets Manager with an IAM role and no stored key |
| Prometheus and Grafana | Metrics of all of the above, with dashboards |
| cert-manager, metrics-server | Webhook certificates and autoscaling metrics |

## Try it

It needs Docker, `kind`, `terraform` and `kubectl`, and no cloud account:

```bash
kind create cluster --config .github/kind/platform.yaml
terraform -chdir=infra/envs/kind init
terraform -chdir=infra/envs/kind apply
KUBE_CONTEXT=kind-platform scripts/wait-apps.sh
KUBE_CONTEXT=kind-platform scripts/verify-platform.sh
```

`verify-platform.sh` checks that the platform does its job, not only that its pods run, and `demo-drift.sh` changes it by hand to see who puts it back:

<p align="center">
  <img src="docs/assets/verify.gif" alt="Every check passes, an unsigned image is refused, and two manual changes are reverted in seconds" width="720">
</p>

On AWS it is `make up` and `make down`. The [runbook](docs/RUNBOOK.md) has the setup and every step.

## Design

- **Terraform stops where Git takes over.** It installs Argo CD and one root Application, and nothing else inside the cluster. [Why](docs/adr/0002-terraform-argocd-boundary.md).
- **No long-lived credentials.** Pods and GitHub Actions exchange a signed token for AWS credentials that expire. CI can plan and cannot apply. [How](docs/adr/0005-ci-identity.md).
- **No secret in Git or in the Terraform state.** Terraform creates empty secrets, and their values are written outside it. [Why](docs/adr/0003-secrets-outside-state.md).
- **Costs nothing when nobody is using it.** About 0.34 USD per hour while it is up. `make up` refuses to start without a budget alert, and `make down` checks that nothing is left. [Figures](docs/COST.md).
- **The same platform on a laptop and in the cloud.** The two environments differ in two values files of a few lines.

## Documentation

- [Architecture](docs/ARCHITECTURE.md): who creates what, in which order, and who repairs it
- [Runbook](docs/RUNBOOK.md): how to run it, and what to do by symptom
- [Cost](docs/COST.md): every resource that bills
- [Agent guardrails](docs/agent-guardrails.md): what coding agents may and may not do in this repository
- Decisions: [cloud provider](docs/adr/0001-cloud-provider.md), [Terraform and Argo CD](docs/adr/0002-terraform-argocd-boundary.md), [secrets](docs/adr/0003-secrets-outside-state.md), [bootstrap and waves](docs/adr/0004-argocd-bootstrap-and-waves.md), [CI identity](docs/adr/0005-ci-identity.md)

## Development

`make -j check` runs what CI runs: format, validation, module tests with mocked providers, tflint, trivy, and schema validation of every manifest. It needs no account and takes about 20 seconds.
