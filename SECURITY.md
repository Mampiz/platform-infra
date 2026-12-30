# Security

Report a vulnerability through [private reporting on GitHub](https://github.com/Mampiz/platform-infra/security/advisories/new), not in a public issue.

## What this repository handles

- **AWS access.** No stored keys. CI gets read-only credentials that last an hour, and only for this repository ([ADR 0005](docs/adr/0005-ci-identity.md)).
- **Workload secrets.** Their values live in AWS Secrets Manager. They are never in Git, in the Terraform state or in CI ([ADR 0003](docs/adr/0003-secrets-outside-state.md)).
- **Admission.** In namespaces labelled for it, images without the expected build provenance are refused.

## Known limits

- **provenance-gate fails open.** Its `failurePolicy` is `Ignore`: if it is down, the image is admitted. When it is up but cannot finish a check in 4 s, the image is refused. Changing the policy waits until the webhook has a record of staying available ([its ADR 0009](https://github.com/Mampiz/provenance-gate/blob/main/docs/decisions/0009-failure-policy-starts-at-ignore.md)).
- **Argo CD deploys with full rights over the cluster**, and its project allows every namespace. The limit is on where manifests come from, not on what they contain.
- **There are no network policies.** Pods can reach each other.
- **This is a portfolio project** that runs for hours at a time. It has one NAT gateway, no backups and nobody on call.
