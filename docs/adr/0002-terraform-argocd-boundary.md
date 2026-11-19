# ADR 0002: Boundary between Terraform and Argo CD

Status: accepted, 2026-11-19

## Context

Two tools describe desired state in this repository. They work differently:

- Terraform computes a plan and changes real resources only when someone runs `apply`. Between runs, nothing watches for drift.
- Argo CD runs inside the cluster, reads Git, and keeps the cluster equal to it continuously.

Each object needs exactly one owner, otherwise the two tools fight over it.

## Decision

| Owner | Resources |
|---|---|
| Terraform | Network (VPC, subnets, routing, NAT), the EKS cluster and node groups, IAM roles and policies, the OIDC provider, the state bucket, DNS, and the one-time installation of Argo CD |
| Argo CD | Everything inside the cluster: cert-manager, webapp-operator, kube-prometheus-stack, the developer portal services, llm-gateway, provenance-gate policies, and `WebApp` resources |

Cases that straddle the boundary are split by where the object lives. A pod that needs AWS access gets its IAM role from Terraform and its ServiceAccount from Argo CD. Each side names the other in a comment, so the link can be traced.

Terraform does not manage Kubernetes workloads with the `kubernetes` or `helm` providers, except for installing Argo CD itself.

## Why not one tool for everything

**Everything in Terraform.** Rejected because:

- A deleted or modified Deployment stays that way until the next `apply`. Nothing reconciles it.
- Kubernetes Secrets end up in plain text in the Terraform state.
- The Kubernetes provider needs the cluster to exist when the plan runs, which is fragile when the same apply creates the cluster. Custom resources are worse, because their definitions must exist at plan time.
- Every application release would need an `apply` with infrastructure credentials, instead of a merge.

**Everything in Argo CD, or in Kubernetes-native tools such as Crossplane.** Rejected because Argo CD runs inside a cluster and cannot create the cluster it runs in. Crossplane still needs a first cluster, and for this scope it adds a layer without adding anything to demonstrate.

## Consequences

- Drift is detected in two different ways. Argo CD reports and can repair it in seconds. For Terraform-owned resources, drift appears only in `terraform plan`, so a scheduled plan in CI with `-detailed-exitcode` is part of the design.
- Argo CD is installed by Terraform once. Whether Argo CD then manages its own upgrades is decided when it is bootstrapped.
- Removing something that Argo CD owns is done in Git. A `kubectl delete` is undone by the next reconciliation.
