terraform {
  required_version = ">= 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region            = var.region
  s3_use_path_style = var.s3_use_path_style

  default_tags {
    tags = { project = "platform-infra", environment = "dev" }
  }
}

module "network" {
  source = "../../modules/network"

  name       = "platform-dev"
  cidr       = "10.0.0.0/16"
  az_count   = 2
  enable_nat = var.enable_nat
}

module "eks" {
  source = "../../modules/eks"

  name                = "platform-dev"
  cluster_version     = var.eks_cluster_version
  subnet_ids          = module.network.private_subnet_ids
  public_access_cidrs = var.eks_public_access_cidrs

  # Pods per node are limited by the addresses its network interfaces hold: 17 on
  # a t3.medium, 35 on a t3.large. The platform runs about 40. Three t3.medium
  # would be cheaper, but they need 6 vCPUs and a new AWS account may run 5.
  node_instance_types = ["t3.large"]
  node_desired_size   = 2
}

# --- Secrets the workloads read --------------------------------------------------
# Only the containers. The values are written by scripts/seed-secrets.sh, so they
# never reach Terraform or its state (ADR 0003). The environment is destroyed
# after every session, so there is no recovery window: the names must be free for
# the next one.
# Trivy AWS-0098 asks for a customer managed key; the AWS managed one is free.
#trivy:ignore:AVD-AWS-0098
resource "aws_secretsmanager_secret" "workload" {
  for_each = {
    llm-gateway = "Provider keys and client keys of llm-gateway."
    scaffolder  = "GitHub token the IDP scaffolder creates repositories with."
  }

  name                    = "platform-dev/${each.key}"
  description             = each.value
  recovery_window_in_days = 0
}

resource "aws_iam_policy" "read_workload_secrets" {
  name        = "platform-dev-read-workload-secrets"
  description = "Read the secrets of the platform workloads and nothing else."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = [for s in aws_secretsmanager_secret.workload : s.arn]
    }]
  })
}

# Assumed by the external-secrets service account that Argo CD creates from
# gitops/platform/templates/external-secrets.yaml. The names must match there.
module "external_secrets_role" {
  source = "../../modules/irsa-role"

  name              = "platform-dev-external-secrets"
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_issuer       = module.eks.oidc_issuer
  namespace         = "external-secrets"
  service_account   = "external-secrets"
  policy_arns       = { read-secrets = aws_iam_policy.read_workload_secrets.arn }
}
