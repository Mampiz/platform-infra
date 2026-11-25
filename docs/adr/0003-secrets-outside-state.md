# ADR 0003: Secrets stay out of the Terraform state

Status: accepted, 2026-11-26

## Context

Terraform writes the full value of every attribute it manages into its state file, in plain text. Marking a variable or an output `sensitive = true` only hides it from the terminal and from plan output: the value still lands in the state. Anyone who can read the state bucket can read every secret that Terraform ever handled.

The platform will need secrets: provider API keys for the LLM gateway, database passwords, tokens. Kubernetes Secrets have the same weakness, because they are base64, not encrypted, unless the cluster encrypts them.

## Decision

1. **Terraform never creates or receives a secret value.** It may create the empty container (an AWS Secrets Manager secret) or the permission to read it, but not put a value in it. The value is written once by hand or by a rotation process, outside Terraform.
2. **Pods read secrets at runtime**, through their own IAM role (IRSA, see the pod identity module), with a policy limited to the single secret they need. The value never enters Git, the state or a Kubernetes manifest.
3. **The state bucket is treated as sensitive anyway**: versioned, encrypted, public access blocked, and readable only by the humans and roles that run Terraform.
4. **Kubernetes Secrets stay encrypted at rest** with a customer managed KMS key, as configured in the EKS module.
5. **A scan runs on every `make check`** and fails the build if a credential-looking string is committed.

## Consequences

- Rotating a secret does not need an `apply`, and an `apply` can never leak one.
- There is one more moving part: the secret has to exist before the workload starts. The runbook for each workload names its secret.
- An operator who needs a secret in a pod depends on a tool that syncs Secrets Manager into the cluster, or on the application reading it directly. Which one is chosen when the first workload needs it.

## Alternatives rejected

- **Passing secrets as Terraform variables.** Simple, but they end up in the state, and often in CI logs and tfvars files.
- **Encrypting secrets into Git** (for example with SOPS). Valid and common, but it puts ciphertext in the repository and adds key management for little benefit at this scale.
