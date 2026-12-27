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

  # A t3.medium takes 17 pods, whatever memory is left: that is how many
  # addresses its network interfaces have. The platform runs about 40, so two
  # nodes are not enough and a third is cheaper than two t3.large.
  node_desired_size = 3
  node_max_size     = 4
}

# --- Secret for llm-gateway ----------------------------------------------------
# Only the container. The value is written by scripts/seed-secrets.sh, so it
# never reaches Terraform or its state (ADR 0003). The environment is destroyed
# after every session, so there is no recovery window: the name must be free
# for the next one.
# Trivy AWS-0098 asks for a customer managed key; the AWS managed one is free.
#trivy:ignore:AVD-AWS-0098
resource "aws_secretsmanager_secret" "llm_gateway" {
  name                    = "platform-dev/llm-gateway"
  description             = "Provider keys and client keys of llm-gateway."
  recovery_window_in_days = 0
}

resource "aws_iam_policy" "read_llm_gateway_secret" {
  name        = "platform-dev-read-llm-gateway-secret"
  description = "Read the llm-gateway secret and nothing else."

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = aws_secretsmanager_secret.llm_gateway.arn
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
  policy_arns       = [aws_iam_policy.read_llm_gateway_secret.arn]
}
