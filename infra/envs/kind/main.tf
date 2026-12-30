# The same Argo CD bootstrap as the real environment, on a local or CI kind
# cluster. State is local and thrown away with the cluster.
terraform {
  required_version = ">= 1.11"

  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
  }
}

# The context is always named, never "whatever kubectl points at": this
# configuration must not be able to reach another cluster by accident.
provider "helm" {
  kubernetes = {
    config_path    = pathexpand(var.kubeconfig)
    config_context = "kind-${var.kind_cluster}"
  }
}

module "argocd" {
  source = "../../modules/argocd"

  environment = "kind"
  repo_url    = var.repo_url
  revision    = var.revision

  # The chart takes Redis from ECR Public, which often refuses GitHub's shared
  # runners with "429 Too Many Requests". This is the same image, by digest.
  chart_values = {
    redis = { image = { repository = "docker.io/library/redis" } }
  }
}
