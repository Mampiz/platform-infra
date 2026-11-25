# platform-infra

Terraform and Argo CD for running a small internal platform for AI workloads on a managed Kubernetes cluster.

> Work in progress. Nothing here is deployable yet.

## What it will run

- [webapp-operator](https://github.com/Mampiz/webapp-operator): Kubernetes operator for the `WebApp` resource
- [idp-backstage](https://github.com/Mampiz/idp-backstage): Backstage developer portal and its Go services
- [llm-gateway](https://github.com/Mampiz/llm-gateway): LLM proxy, with Redis
- [provenance-gate](https://github.com/Mampiz/provenance-gate): admission control tying a workload to its build, enforcing in the cluster

## How it is split

- **Terraform** builds what exists before or outside the cluster: network, cluster, IAM, state storage, and the first Argo CD install.
- **Argo CD** reconciles everything inside the cluster from this repository.

Everything comes up and goes down on demand, and is tested locally on `kind` and an AWS emulator before it touches a real cloud account.

## Decisions

- [ADR 0001: cloud provider and Kubernetes service](docs/adr/0001-cloud-provider.md)
- [ADR 0002: boundary between Terraform and Argo CD](docs/adr/0002-terraform-argocd-boundary.md)
- [ADR 0003: secrets stay out of the Terraform state](docs/adr/0003-secrets-outside-state.md)
- [Agent guardrails](docs/agent-guardrails.md)
