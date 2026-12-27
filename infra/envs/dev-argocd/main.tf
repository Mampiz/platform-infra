# Argo CD on the EKS cluster of infra/envs/dev. It is a separate configuration
# because the helm provider needs a cluster that already answers: configuring it
# from a resource created in the same apply fails on the first run and on every
# destroy.
terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3"
    }
  }
}

provider "aws" {
  region = var.region
}

data "terraform_remote_state" "dev" {
  backend = "s3"

  config = {
    bucket = var.state_bucket_name
    key    = "dev/terraform.tfstate"
    region = var.region
  }
}

data "aws_eks_cluster" "this" {
  name = data.terraform_remote_state.dev.outputs.cluster_name
}

# A token is requested for every run instead of being stored: EKS tokens last
# 15 minutes, and one read from a data source would end up in the state.
provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", data.aws_eks_cluster.this.name, "--region", var.region]
    }
  }
}

module "argocd" {
  source = "../../modules/argocd"

  environment = "eks"
  revision    = var.revision

  platform_values = {
    externalSecrets = {
      roleArn = data.terraform_remote_state.dev.outputs.external_secrets_role_arn
      region  = var.region
    }
  }
}
