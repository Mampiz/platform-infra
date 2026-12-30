# The one thing Terraform installs inside the cluster (ADR 0002). Everything
# after this comes from Git.
resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  version          = var.chart_version
  namespace        = "argocd"
  create_namespace = true

  values = [file("${path.module}/values.yaml"), yamlencode(var.chart_values)]

  # Nothing can use Argo CD before it answers, so do not report success earlier.
  wait    = true
  timeout = 600
}

# The root Application: it points at gitops/platform, which renders one
# Application per component. A chart is used instead of kubernetes_manifest
# because that resource needs the Application CRD to exist while planning, and
# on a new cluster it does not.
resource "helm_release" "root" {
  name       = "platform-root"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  version    = var.apps_chart_version
  namespace  = helm_release.argocd.namespace

  values = [yamlencode({
    applications = {
      platform = {
        namespace = "argocd"
        project   = "default"

        source = {
          repoURL        = var.repo_url
          targetRevision = var.revision
          path           = "gitops/platform"
          helm = {
            valueFiles = ["values.yaml", "values-${var.environment}.yaml"]
            # What only Terraform knows (role ARNs, the revision under test) is
            # handed over here instead of being copied into Git by hand.
            valuesObject = merge(var.platform_values, {
              source = {
                repoURL        = var.repo_url
                targetRevision = var.revision
              }
            })
          }
        }

        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = "argocd"
        }

        syncPolicy = {
          automated = {
            prune    = true
            selfHeal = true
          }
        }
      }
    }
  })]
}
