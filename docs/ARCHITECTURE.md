# Architecture

## Who creates what

```mermaid
flowchart TB
  person([Person]) -->|make bootstrap, once| boot
  person -->|make up / make down| dev
  gha([GitHub Actions]) -->|plan only, short-lived credentials| account

  subgraph tf [Terraform]
    boot[bootstrap<br/>state bucket, budget alert]
    account[account<br/>GitHub identity provider, CI role]
    dev[envs/dev<br/>network, EKS, IAM roles, empty secrets]
    argostack[envs/dev-argocd<br/>Argo CD and one root Application]
    dev --> argostack
  end

  argostack --> root
  git[(gitops/ in this repository)] -->|pulled continuously| root

  subgraph cluster [Inside the cluster, owned by Argo CD]
    root[platform<br/>root Application]
    root --> w0[wave 0<br/>cert-manager, metrics-server, external-secrets]
    w0 --> w1[wave 1<br/>secret store]
    w1 --> w2[wave 2<br/>Prometheus and Grafana]
    w2 --> w3[wave 3<br/>webapp-operator, provenance-gate]
    w3 --> w4[wave 4<br/>IDP services, llm-gateway]
    w4 --> w5[wave 5<br/>workloads]
  end
```

Terraform stops at the root Application. The reasons are in [ADR 0002](adr/0002-terraform-argocd-boundary.md), and the waves are explained in [ADR 0004](adr/0004-argocd-bootstrap-and-waves.md).

## Four stacks, four lifetimes

| Directory | Lives | State |
|---|---|---|
| `infra/bootstrap` | As long as the account | A local file, because the bucket cannot hold its own state |
| `infra/account` | As long as the account | Bucket, `account/` |
| `infra/envs/dev` | One session | Bucket, `dev/` |
| `infra/envs/dev-argocd` | One session | Bucket, `dev-argocd/` |

`infra/envs/kind` is the local twin of `dev-argocd`: the same module, on a kind cluster.

## How a pod gets a secret without a key

```mermaid
sequenceDiagram
  participant ESO as external-secrets pod
  participant STS as AWS STS
  participant SM as Secrets Manager
  participant GW as llm-gateway pod

  Note over ESO: the cluster signs a token that names<br/>the namespace and the service account
  ESO->>STS: AssumeRoleWithWebIdentity(token)
  STS->>STS: is the issuer registered, and does the subject<br/>match the role's trust policy exactly?
  STS-->>ESO: credentials that expire
  ESO->>SM: GetSecretValue(platform-dev/llm-gateway)
  SM-->>ESO: value
  ESO->>GW: Kubernetes Secret, encrypted at rest with KMS
```

GitHub Actions gets its credentials with the same exchange. Only the issuer and the subject change: `token.actions.githubusercontent.com` instead of the cluster, and the repository and event instead of the service account. See [ADR 0005](adr/0005-ci-identity.md).

## What differs between kind and EKS

Two values files, on purpose very short:

| | kind | EKS |
|---|---|---|
| Secret store | `fake`, with fixed worthless values | Secrets Manager through an IAM role |
| metrics-server | Accepts kind's self-signed kubelets | Defaults |

Everything else is identical, so a component that passes on kind is the one that runs on EKS. What kind cannot prove is what does not exist there: IAM, the network, node limits.

## Who repairs what

| Someone changes | Repaired by | How fast |
|---|---|---|
| A Deployment that is in Git | Argo CD | Seconds |
| A Deployment that webapp-operator created | webapp-operator. Argo CD does not know the object: only the `WebApp` is in Git | Seconds |
| A subnet, a role, anything of Terraform | Nobody. The next plan reports it | When someone runs a plan |

`scripts/demo-drift.sh` times the first two, and `make drift` shows the third.
