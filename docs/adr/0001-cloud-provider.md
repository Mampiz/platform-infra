# ADR 0001: Cloud provider and Kubernetes service

Status: accepted, 2026-11-19

## Context

platform-infra moves a set of Kubernetes workloads (a Go operator, a developer portal with its Go services, an LLM gateway, an admission controller) from local `kind` demos to a managed cluster, with Terraform for the infrastructure and Argo CD for everything inside the cluster.

Constraints that shape the choice:

- The project is self-funded. Everything comes up and goes down on demand, and anything that bills while idle is called out.
- Everything that can be tested locally is, before it touches a real account.
- The result should use a cloud that employers in the target market ask for, so the work is relevant outside this repository.

## Options

| | AWS EKS | Google GKE | Azure AKS |
|---|---|---|---|
| Control plane | 0.10 USD per cluster hour, 0.60 with extended version support | 0.10 USD per cluster hour, with a monthly credit of 74.40 USD per billing account that covers one zonal or Autopilot cluster | Free tier available (not re-checked for this ADR) |
| Local testing of the cloud APIs | Official AWS Emulator, verified here for VPC, S3 and IAM basics, and for S3 state locking | Not evaluated | Not evaluated |
| Local testing of the cluster itself | Not available: EKS is not emulated | Not evaluated | Not evaluated |

Prices for EKS and GKE were checked on the providers' pricing pages on 2026-11-19.

## Decision

AWS, with EKS, in region `eu-west-1`.

Reasons:

1. **Demand.** In the postings reviewed for this project, AWS with Kubernetes covers most of the relevant roles, and Terraform is the most common missing skill. Azure appears in a minority and GCP in almost none of the reviewed set.
2. **Continuity.** The author already has AWS experience (container services, load balancing, managed databases). EKS extends that line instead of starting a third cloud.
3. **Tooling already in place.** The AWS Emulator, an S3 remote state with native locking, and a `make check` gate (format, validate, tflint, trivy) are working before any real account exists.
4. **The hard parts are the point.** OIDC federation for CI without static keys, least-privilege IAM and pod-level identity are difficult on EKS, and they are what this project is meant to demonstrate.

Region `eu-west-1` is chosen for the breadth of services and, usually, lower prices than other European regions. The exact figures are confirmed with the AWS pricing calculator before the first apply.

## Consequences

- **Cost.** The control plane is 0.10 USD per hour. The NAT gateway and the worker nodes dominate the bill, so the working estimate is about 0.30 USD per hour of cluster time, and tens of dollars in total with `make down` after every session. These estimates are not yet verified. A budget alert is created before the first real `apply`.
- **Risk.** No emulator validates EKS, IAM policies or security groups, so errors in those areas appear only on a real account. Mitigation: a short real smoke apply at the end of the Terraform and Argo CD bootstrap phase, instead of leaving all real AWS work to the end.
- **Left out.** GKE and AKS are not implemented. Azure, which appears more often in job postings than GCP, is a candidate for a later extension, not part of this scope.

## Revisit if

- Real costs are more than double the estimate.
- EKS proves unworkable for the available budget and a cheaper managed service would still demonstrate the same skills.
