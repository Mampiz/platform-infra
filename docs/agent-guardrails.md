# Agent guardrails

Coding agents write most of the Terraform and manifests in this repository. They can propose and validate changes; they cannot change real infrastructure. These are the controls that keep it that way, layered so that no single one has to be perfect.

## Layers

| Layer | What it does | What it does not do | Status |
|---|---|---|---|
| Instructions (`CLAUDE.md`) | States the intent: any command that creates, changes or deletes real resources is handed to a human | Nothing enforces it; long sessions and prompt injection can override it | In place |
| Command deny rules (`.claude/settings.json`) | Blocks `terraform apply`, `destroy`, `state rm`, `kubectl delete`, `argocd app delete` and the `make` targets that wrap them, in every permission mode | Matches command text only, so `bash -c` or an unlisted wrapper can slip past | In place (`.claude/settings.json`), loaded from the next session |
| Sandbox | Limits which files and hosts agent shell commands can reach; no read access to `~/.aws`, `~/.kube`, `~/.ssh` | Does not understand what a Terraform command will do | Planned |
| Credentials | Agents use a read-only AWS role that can run `plan` but cannot create or delete anything; applies use a separate human role | Nothing: this is the real boundary | Planned, before the first real AWS account |

`prevent_destroy` is set on stateful resources (state bucket, databases, persistent volumes) as a last line, independent of who runs the command.

## Verification before review

Every change passes these before a human reads the plan. Validity and security are separate checks: a file can be valid and insecure.

1. `terraform fmt -check -recursive` and `terraform validate`
2. `tflint`
3. `trivy config .`
4. `kubeconform` with a pinned Kubernetes version and CRD schemas
5. `terraform plan -out=tfplan`, read by a human, with a policy check that fails any plan that deletes a stateful resource
6. `terraform test` or Terratest where a module has logic

## Rules of thumb

- One agent per Terraform state at a time.
- An emulator run proves the code is well formed, not that IAM or security groups are correct: emulators do not evaluate IAM.
- A check that was not run is reported as not run, never as passed.
