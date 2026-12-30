# Runbook

## Locally, on kind

Needs Docker, about 5 GB of free memory, and the tools in [Tools](#tools).

```bash
kind create cluster --config .github/kind/platform.yaml
terraform -chdir=infra/envs/kind init
terraform -chdir=infra/envs/kind apply
KUBE_CONTEXT=kind-platform scripts/wait-apps.sh
KUBE_CONTEXT=kind-platform scripts/verify-platform.sh
KUBE_CONTEXT=kind-platform scripts/demo-drift.sh
```

Argo CD deploys what is pushed, not what is on disk. To try a branch: `terraform -chdir=infra/envs/kind apply -var revision=my-branch`.

The `platform-e2e` workflow does exactly this on every change.

## On AWS

A person runs this section. Prices are in [COST.md](COST.md).

### Once per account

A new account gets 100 USD in credits, and up to 100 more for small tasks (creating a budget is one of them). Three things to know:

- **Choose the paid plan.** The free plan leaves out services that could use up the credits quickly, and AWS does not say whether EKS is one of them. Credits work on both plans.
- **Do not enable AWS Organizations or IAM Identity Center for it.** Joining an organisation ends the credits. That is why step 1 creates a plain IAM user.
- **Create the account when you are ready to use it.** The credits have an expiry date from the day it is opened. It is in the Credits page of the billing console, and AWS's own pages do not agree on it (6 or 12 months).

1. In the AWS console, turn on MFA for the root user. Then create an IAM user with `AdministratorAccess` and its own MFA, and use that one from now on.
2. Sign in from the terminal. It opens the browser and stores no access key:

   ```bash
   aws login --profile platform-infra-login
   ```

3. Terraform's AWS provider 5 does not read that kind of session, so give it one that does. This adds a profile that asks the CLI for fresh credentials whenever they expire:

   ```bash
   aws configure set region eu-west-1 --profile platform-infra
   ```

   ```bash
   aws configure set credential_process "aws configure export-credentials --profile platform-infra-login --format process" --profile platform-infra
   ```

4. Create the state bucket, the budget alert and the read-only CI role:

   ```bash
   make bootstrap
   ```

   It asks for an address for the alerts, and Terraform asks for `yes` twice. Keep `infra/bootstrap/terraform.tfstate`: it is the only state that lives on this machine.

### Every session

The repository has to be public: Argo CD reads it from inside the cluster, without a credential. `make up` checks it before it creates anything.

| Step | Command | Time | Asks |
|---|---|---|---|
| Up | `make up` | about 25 minutes, most of it EKS | `yes` once |
| Prove it works | `make verify` | 3 minutes | nothing |
| Measure the operator | `make scale` | 3 minutes | nothing |
| Show Terraform drift | `make drift` | 1 minute | nothing |
| Down | `make down` | about 15 minutes | `yes` once |

The times are estimates until the first real session.

`make down` ends by listing anything that still bills. If it reports something, run it again. `make leftovers` repeats only that check.

### Look around

| What | Command | Then open |
|---|---|---|
| Argo CD | `kubectl --context platform-dev -n argocd port-forward svc/argocd-server 8080:80` | http://localhost:8080, user `admin` |
| Grafana | `kubectl --context platform-dev -n monitoring port-forward svc/grafana 3000:80` | http://localhost:3000, user `admin`, password from `make grafana-password` |

The Argo CD password is in the cluster: `kubectl --context platform-dev -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d`.

## When something is wrong

| Symptom | Likely cause | What to do |
|---|---|---|
| `no AWS session` | The login expired | `aws login --profile platform-infra-login` |
| `this account may run N vCPUs` | Default quota of a new account | Run the command it prints and wait for the approval |
| `kubectl` times out against EKS | Your public address changed. The API only accepts the one `make up` ran from | `make up` again: it changes the allowed address and nothing else |
| `Error acquiring the state lock` | Another run is active, or one was killed | Check that nobody is running Terraform, then `terraform force-unlock <id>` |
| Every application says `Unknown` | Argo CD cannot read the repository, for example a private copy of this one | Add a [repository secret](https://argo-cd.readthedocs.io/en/stable/operator-manual/declarative-setup/#repositories) in the `argocd` namespace |
| `llm-gateway` waits in `CreateContainerConfigError` | The secret has no value | `scripts/seed-secrets.sh`, then `kubectl -n external-secrets get clustersecretstore platform -o yaml` for the reason |
| `AccessDenied` in external-secrets | The names in the IAM trust policy and the service account differ | Compare `infra/envs/dev/main.tf` with `gitops/platform/templates/external-secrets.yaml` |
| Unsigned images are admitted in `governed` | provenance-gate is down, and its `failurePolicy` is `Ignore` | `kubectl -n provenance-gate-system get pods` |
| `make down` stops halfway | Usually a dependency that takes longer to go | Run it again: destroying is repeatable |

## Tools

Versions used in CI: terraform 1.17.2, kind 0.33.0, helm 4.2.4, tflint 0.66.0, trivy 0.76.2, kubeconform 0.8.0. For AWS, also the AWS CLI 2.32 or newer (for `aws login`).
