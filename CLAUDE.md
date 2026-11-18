# platform-infra

Integrator repo that moves Josep's Kubernetes projects (webapp-operator, idp-backstage, llm-gateway, provenance-gate) from local `kind` demos to a managed cloud cluster with Terraform and Argo CD. Code is written by AI agents under Josep's direction: he decides, reviews, and runs every change to real infrastructure. The controls on what agents may do are in `docs/agent-guardrails.md`.

## Status

Phase 0 (AI workflow and repo setup). There is no Terraform or Argo CD code yet. Target cloud is AWS with EKS, pending ADR 0001 in Phase 1. Current phase and checklist: `PROGRESS.md` (local only).

## Hard rules

1. **Never change real infrastructure.** Do not run `terraform apply`, `terraform destroy`, `terraform apply -destroy`, `terraform state rm`, `terraform state push`, `terraform import` against a real backend, `kubectl delete`, `argocd app delete`, `argocd app sync`, or any `make` target that wraps them (for example `make down`). Write the command and explain what it will do; Josep runs it. Some of these are also blocked in `.claude/settings.json`, but the list there only matches exact text, so this rule covers the intent: if a command would create, change or delete real resources, stop and hand it over.
2. **Do not edit `.claude/settings.json`** or anything that loosens permissions without Josep's explicit approval in the current session.
3. **Local first.** Use `kind` for Kubernetes and the AWS emulator for AWS APIs. Real AWS is for the final phases only. The emulator does not evaluate IAM, so a working plan there says nothing about IAM or security groups being correct.
4. **Flag continuous cost.** Any resource that bills while idle (NAT gateway, EKS control plane, load balancers, ElastiCache, nodes) is named explicitly with an hourly estimate. Everything must come up and go down on demand.
5. **No secrets in Git or in Terraform state.** Mark sensitive variables `sensitive = true`, read secrets from a secret store at runtime, and never print credentials in output.
6. **Never claim a check passed without running it.** If a tool is missing or a check was skipped, say so.

## Terraform and Argo CD boundary

- Terraform owns what exists before the cluster or outside it: VPC, subnets, NAT, EKS, node groups, IAM roles, the state bucket, DNS, and the initial Argo CD install.
- Argo CD owns everything inside the cluster: cert-manager, webapp-operator, kube-prometheus-stack, the IDP services, llm-gateway, provenance-gate policies, `WebApp` resources.
- Split case: a pod that needs AWS access gets its IAM role from Terraform and its ServiceAccount from Argo CD. Both halves must reference each other by name, documented next to the role.
- Do not manage Kubernetes workloads with the Terraform `kubernetes` or `helm` providers beyond the Argo CD bootstrap.

## Terraform conventions

- Pin Terraform and provider versions in `required_version` and `required_providers`.
- Every variable has a `type` and a `description`. No hardcoded account IDs or regions.
- `prevent_destroy` on stateful resources (state bucket, databases, persistent volumes).
- One agent per Terraform state at a time. No parallel agents against the same backend.

## Verification before handing a change to Josep

Run `make check` (format, validate, tflint, trivy config; it fails on any HIGH or CRITICAL finding). For a Terraform change, then run `terraform plan -out=tfplan` and summarise what it creates, changes and destroys. For Kubernetes manifests also run `kubeconform` with a pinned Kubernetes version (no manifests yet, so no make target yet).

A trivy exception needs a `#trivy:ignore:<id>` comment with the reason next to it. Never silence a finding without saying why.

Installed: `terraform`, `tflint`, `trivy`, `kubeconform`, `kind`, `kubectl`, `helm`, `make`. Not yet installed: `aws` CLI, `argocd`.

## Local AWS emulator

Start it with `EMULATOR_TELEMETRY=off aws-emulator` (HTTPS on 127.0.0.1:9297, everything in memory), then `source experiments/aws-emulator/env.sh` in the shell that runs Terraform: it points the AWS variables at the emulator and unsets real credentials. Pin the AWS provider to `~> 5.0` against it. Stop the emulator when you finish: it uses RAM, and everything it created disappears on stop.

## Repo map

- `README.md`: public overview.
- `docs/agent-guardrails.md`: what coding agents may and may not do here, and how it is enforced.

Local only, in `.gitignore`, never commit them:

- `PROGRESS.md`: phase plan and status.
- `.ai/workflow.md`: model per task, session rules, usage log.
- `.ai/research/`: sourced research behind the workflow.
- `.ai/review-queue.md`: spaced repetition queue for Josep.
- `LEARNING.md`: Josep's own notes. **Never edit it.**

Add new top-level directories here when they are created. Do not list paths that do not exist.

## Git

- Private repo `Mampiz/platform-infra`, public after Phase 3. Anything committed stays in history, so check what is staged before every commit.
- Commit and push each finished, verified unit of work. Never push Terraform that has not passed the verification steps above.
- Commits: Conventional Commits, `type(scope): imperative summary`, lowercase, one line, 45 to 80 characters, describing the change, not the process. No body unless a gotcha needs one. No `Co-Authored-By` or other AI trailers.

## Writing style

- Everything in the repo is in English: code, comments, commits, docs, script output.
- No em dashes anywhere. Use a comma, colon, full stop or brackets.
