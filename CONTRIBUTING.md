# Contributing

1. Create a branch. Argo CD deploys what is pushed, so changes under `gitops/` are tested from the branch.
2. Run `make -j check`. It needs no cloud account.
3. Open a pull request. CI repeats the checks, and builds the whole platform on kind when `gitops/`, `scripts/` or the Argo CD module change.

Where things go:

| Change | Place |
|---|---|
| A new platform component | One file in `gitops/platform/templates`, its version in `values.yaml`, its repository in `project.yaml`, and `EXPECTED` in `scripts/wait-apps.sh` |
| Something that exists outside the cluster | A module in `infra/modules`, with tests |
| A decision with alternatives | A new file in `docs/adr` |

Commits follow [Conventional Commits](https://www.conventionalcommits.org), one line, in the imperative. A Trivy exception needs a comment with its reason.
