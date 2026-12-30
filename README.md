<h1 align="center">platform-infra</h1>

<p align="center">
  An internal platform for AI workloads on Kubernetes, from an empty AWS account to running services.<br>
  Terraform builds the ground. Argo CD builds everything on it, from this repository.
</p>

<p align="center">
  <a href="https://github.com/Mampiz/platform-infra/actions/workflows/checks.yml"><img alt="checks" src="https://github.com/Mampiz/platform-infra/actions/workflows/checks.yml/badge.svg"></a>
  <a href="https://github.com/Mampiz/platform-infra/actions/workflows/platform-e2e.yml"><img alt="platform-e2e" src="https://github.com/Mampiz/platform-infra/actions/workflows/platform-e2e.yml/badge.svg"></a>
  <img alt="Terraform 1.17" src="https://img.shields.io/badge/Terraform-1.17-7B42BC?logo=terraform&logoColor=white">
  <img alt="Kubernetes 1.36" src="https://img.shields.io/badge/Kubernetes-1.36-326CE5?logo=kubernetes&logoColor=white">
  <img alt="Argo CD" src="https://img.shields.io/badge/GitOps-Argo%20CD-EF7B4D?logo=argo&logoColor=white">
  <a href="LICENSE"><img alt="License: MIT" src="https://img.shields.io/badge/license-MIT-blue"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/architecture-dark.svg">
    <img src="docs/assets/architecture-light.svg" width="100%" alt="Terraform creates the AWS account resources and an EKS cluster. Argo CD, inside the cluster, pulls the gitops directory and installs the workloads, the platform services, the guards and the monitoring">
  </picture>
</p>

> [!NOTE]
> **Status.** The whole platform is built from nothing and verified on `kind` in CI, on every change to it. The AWS side is written and tested with mocked providers, and has not been applied to a real account yet.

**Contents:** [Results](#results) · [Tour](#tour) · [Try it](#try-it) · [Design](#design) · [What runs on it](#what-runs-on-it) · [Repository](#repository) · [Documentation](#documentation)

## Results

Measured in CI, on a two-core runner:

| Question | Measured |
|---|---|
| How long from an empty cluster to the whole platform? | 11 applications and 35 pods, healthy in 3.5 to 5 minutes |
| Somebody changes a Deployment by hand. How long does it last? | Less than 2 seconds |
| Does an image from an unknown build get in? | No. The cluster refuses it, and admits the one built by the trusted workflow |
| Can the operator take a hundred services at once? | Every object of the 100 exists after 5 to 8 seconds |
| Does a second `terraform plan` find anything to change? | No changes |

## Tour

**One `terraform apply`, and the cluster fills itself.** Terraform installs Argo CD and one Application. That one brings the others, in waves, because a webhook has to exist before the resources it checks.

<p align="center">
  <img src="docs/assets/bootstrap.gif" width="760" alt="Argo CD brings up ten components in six waves on an empty cluster">
</p>

**Everything that runs is in Git.** The root Application comes from [`gitops/platform`](gitops/platform), and each of the others is a chart or a directory at a pinned version.

<p align="center">
  <img src="docs/assets/argocd-platform.png" width="100%" alt="Argo CD: the platform application owns ten others, all Healthy and Synced">
</p>

**One small resource becomes a service.** The [`WebApp`](gitops/components/workloads/hello.yaml) in Git says what a developer cares about: the image, the port, how far it may scale. [webapp-operator](https://github.com/Mampiz/webapp-operator) creates the rest and keeps it that way.

<p align="center">
  <img src="docs/assets/argocd-workloads.png" width="100%" alt="Tree of the workloads application: each WebApp owns a Deployment, a Service, an autoscaler and a disruption budget">
</p>

**The dashboards come with it.** [llm-gateway](https://github.com/Mampiz/llm-gateway) under a load that goes over its limit on purpose:

<p align="center">
  <img src="docs/assets/grafana-llm-gateway.png" width="100%" alt="Grafana dashboard of llm-gateway: error rate, throughput by outcome, latency, time to first token, tokens per second and rate limiting">
</p>

<details>
<summary>The dashboard of webapp-operator, while 60 WebApps are created at once</summary>
<br>
<img src="docs/assets/grafana-webapp-operator.png" width="100%" alt="Grafana dashboard of webapp-operator: reconciles per second, no errors, latency and objects created">
</details>

**It is tested by what it does, not by what is running.** `verify-platform.sh` uses the platform the way its users do, and `demo-drift.sh` breaks it by hand to see who repairs it.

<p align="center">
  <img src="docs/assets/verify.gif" width="760" alt="Every check passes, an unsigned image is refused, and two manual changes are reverted in seconds">
</p>

<p align="center"><sub>Everything above comes from CI runs on <code>kind</code>. The <a href="docs/assets/README.md">captures</a> can be taken again with one workflow.</sub></p>

## Try it

It needs Docker, `kind`, `terraform` and `kubectl`, and no cloud account:

```bash
kind create cluster --config .github/kind/platform.yaml
terraform -chdir=infra/envs/kind init
terraform -chdir=infra/envs/kind apply
export KUBE_CONTEXT=kind-platform
scripts/wait-apps.sh
scripts/verify-platform.sh
```

On AWS it is `make up` and `make down`. The [runbook](docs/RUNBOOK.md) has the setup and every step.

## Design

- **Terraform stops where Git takes over.** Two tools that own the same object fight over it. Terraform creates what exists before the cluster, and nothing inside it except Argo CD. [ADR 0002](docs/adr/0002-terraform-argocd-boundary.md)
- **No long-lived credentials.** Pods and GitHub Actions exchange a signed token for AWS credentials that expire. CI can plan and cannot apply. [ADR 0005](docs/adr/0005-ci-identity.md)
- **No secret in Git or in the Terraform state.** Terraform creates empty secrets, and their values are written outside it. [ADR 0003](docs/adr/0003-secrets-outside-state.md)
- **It costs nothing when nobody uses it.** About 0.34 USD per hour while it is up, calculated from list prices. `make up` refuses to start without a budget alert, and `make down` checks that nothing is left. [Cost](docs/COST.md)
- **The same platform on a laptop and in the cloud.** The two environments differ in two values files of a few lines.
- **Coding agents propose, a person applies.** Agents write most of this code, and cannot change real infrastructure. [Guardrails](docs/agent-guardrails.md)

## What runs on it

| Component | What it does here |
|---|---|
| [webapp-operator](https://github.com/Mampiz/webapp-operator) | Turns a small `WebApp` resource into a Deployment, a Service, an autoscaler and a disruption budget |
| [llm-gateway](https://github.com/Mampiz/llm-gateway) | One API in front of several LLM providers, with rate limits, failover and a cache in Redis |
| [idp-backstage](https://github.com/Mampiz/idp-backstage) services | Create a new service from a template and report the status of the ones running |
| [provenance-gate](https://github.com/Mampiz/provenance-gate) | Refuses images that were not built by the expected workflow |
| external-secrets | Brings secrets from AWS Secrets Manager with an IAM role and no stored key |
| Prometheus and Grafana | Metrics of all of the above, with dashboards |
| cert-manager, metrics-server | Webhook certificates and autoscaling metrics |

The first four are projects of mine. Serving models on GPUs is the next layer, in a repository of its own: [inference-platform](https://github.com/Mampiz/inference-platform).

## Repository

```
infra/modules/       network, eks, irsa-role, github-oidc-role, argocd, each with its tests
infra/bootstrap/     state bucket and budget alert, once per account
infra/account/       identity of GitHub Actions, once per account
infra/envs/          dev and dev-argocd on AWS, kind on a laptop and in CI
gitops/platform/     one Argo CD Application per component
gitops/components/   what those Applications deploy from here
scripts/             verify, break and measure the platform
docs/                architecture, runbook, cost, decisions
```

`make -j check` runs what CI runs: format, validation, module tests with mocked providers, tflint, trivy, and schema validation of every manifest. It needs no account and takes about 20 seconds.

## Documentation

- [Architecture](docs/ARCHITECTURE.md): who creates what, in which order, and who repairs it
- [Runbook](docs/RUNBOOK.md): how to run it, and what to do by symptom
- [Cost](docs/COST.md): every resource that bills
- [Agent guardrails](docs/agent-guardrails.md): what coding agents may and may not do in this repository
- Decisions: [cloud provider](docs/adr/0001-cloud-provider.md), [Terraform and Argo CD](docs/adr/0002-terraform-argocd-boundary.md), [secrets](docs/adr/0003-secrets-outside-state.md), [bootstrap and waves](docs/adr/0004-argocd-bootstrap-and-waves.md), [CI identity](docs/adr/0005-ci-identity.md)
- [Contributing](CONTRIBUTING.md) and [security](SECURITY.md)

## License

[MIT](LICENSE)
