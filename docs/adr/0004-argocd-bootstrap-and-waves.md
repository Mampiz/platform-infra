# ADR 0004: How Argo CD is bootstrapped, and in what order the platform comes up

Status: accepted, 2026-12-27

## Context

ADR 0002 lets Terraform install Argo CD and nothing else inside the cluster. That leaves three questions: how the first Application gets there, what brings up the rest, and how components wait for each other. cert-manager has to answer before anything asks for a certificate, and the ServiceMonitor type has to exist before anything declares one.

## Decision

1. **Terraform installs two Helm releases**: Argo CD, and a chart that contains one root Application. It lives in its own stack, `infra/envs/dev-argocd`.
2. **The root Application renders `gitops/platform`**, a chart with one Application per component. Adding a component is adding a file.
3. **Sync waves order the components**, and a health check for the Application type makes them wait. Argo CD removed that check from its defaults, and without it every wave starts at once.
4. **Failed syncs are retried.** A webhook answers a few seconds after its Deployment is reported as available. Waves cannot see that gap, a retry can.
5. **An AppProject limits the repositories** Applications may deploy from.
6. **Terraform passes to Argo CD what only it knows**, such as role ARNs, as values of the root Application. Never secrets: those values are readable in the state and in the cluster.

## Alternatives rejected

- **`kubernetes_manifest` for the root Application.** It needs the Application type to exist while planning. On a new cluster it does not, so the first apply fails.
- **Argo CD in the same stack as the cluster.** The Helm provider would be configured from a cluster created in the same run. It fails on the first apply, and again on destroy.
- **ApplicationSet.** It pays off with several clusters or teams. Here it would add a controller and a template language to generate ten files.
- **Argo CD managing its own upgrades.** Two owners for one release: Terraform would see each upgrade as drift. An upgrade is a version change in the module and an apply.

## Consequences

- A new cluster needs no manual step after `apply`.
- A component that never becomes healthy stops every later wave. That is intended, and `scripts/wait-apps.sh` prints which one it is.
- Argo CD reads this repository without a credential, because it is public. A private copy needs one, created outside Terraform, for the same reason as every other secret.
