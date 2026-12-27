# Agent guardrails

Coding agents write most of the Terraform and manifests in this repository. They can propose and validate changes; they cannot change real infrastructure. These are the controls that keep it that way, layered so that no single one has to be perfect.

## Layers

| Layer | What it does | What it does not do | Status |
|---|---|---|---|
| Instructions (`CLAUDE.md`) | States the intent: any command that creates, changes or deletes real resources is handed to a human | Nothing enforces it; long sessions and prompt injection can override it | In place |
| Command deny rules (`.claude/settings.json`) | Blocks `terraform apply`, `destroy`, `state rm`, `kubectl delete`, `argocd app delete` and the `make` targets that wrap them, in every permission mode | Matches command text only, so `bash -c` or an unlisted wrapper can slip past | In place (`.claude/settings.json`) |
| Sandbox | Limits which files and hosts agent shell commands can reach; no read access to `~/.aws`, `~/.kube`, `~/.ssh` | Does not understand what a Terraform command will do | Planned |
| Credentials | CI gets a role that can only read ([ADR 0005](adr/0005-ci-identity.md)). A person signs in with `aws login` for each session, and no key is stored on disk | While that session is open, a process on the same machine could use it. Close it with `aws logout` | Written, not applied yet |

`prevent_destroy` is set on stateful resources (state bucket, databases, persistent volumes) as a last line, independent of who runs the command.

## Verification before review

Every change passes these before a human reads the plan. Validity and security are separate checks: a file can be valid and insecure.

1. `terraform fmt -check -recursive` and `terraform validate`
2. `terraform test`, with mocked providers
3. `tflint`
4. `trivy config` for misconfigurations and `trivy fs` for committed secrets
5. `kubeconform` on everything Argo CD will render, with a pinned Kubernetes version and CRD schemas
6. The whole platform on a new kind cluster, in CI, for changes to `gitops/`
7. `terraform plan`, read by a human

Steps 1 to 5 are `make check`, on a laptop and in CI.

## Rules of thumb

- One agent per Terraform state at a time.
- An emulator run proves the code is well formed, not that IAM or security groups are correct: emulators do not evaluate IAM.
- A check that was not run is reported as not run, never as passed.
