# What the AWS account needs once, whatever environments exist: GitHub as an
# identity provider, and the role CI uses to run terraform plan.
#
# It is not part of infra/envs/dev because dev is destroyed after every session,
# and it is not in infra/bootstrap because that one keeps its state on a laptop.
# Everything here is free.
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
  region = var.region

  default_tags {
    tags = { project = "platform-infra", environment = "account" }
  }
}

data "aws_caller_identity" "current" {}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

locals {
  account_id = data.aws_caller_identity.current.account_id

  # A plan refreshes every resource, so it needs to describe what this repository
  # manages. It never writes, and it cannot read the value of any secret.
  plan_policy = {
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "ReadTerraformState"
        Effect   = "Allow"
        Action   = ["s3:GetObject"]
        Resource = ["arn:aws:s3:::${var.state_bucket_name}/dev/*", "arn:aws:s3:::${var.state_bucket_name}/account/*"]
      },
      {
        Sid      = "ListTerraformState"
        Effect   = "Allow"
        Action   = ["s3:ListBucket"]
        Resource = "arn:aws:s3:::${var.state_bucket_name}"
      },
      {
        # Describe calls do not support resource-level permissions, so the
        # region is the tightest limit available.
        Sid       = "DescribeNetworkAndKeys"
        Effect    = "Allow"
        Action    = ["ec2:Describe*", "kms:ListAliases", "logs:DescribeLogGroups"]
        Resource  = "*"
        Condition = { StringEquals = { "aws:RequestedRegion" = var.region } }
      },
      {
        Sid    = "ReadPlatformResources"
        Effect = "Allow"
        Action = [
          "eks:DescribeCluster", "eks:DescribeNodegroup", "eks:ListTagsForResource",
          "logs:ListTagsForResource",
          "secretsmanager:DescribeSecret", "secretsmanager:GetResourcePolicy",
        ]
        Resource = [
          "arn:aws:eks:${var.region}:${local.account_id}:cluster/platform-*",
          "arn:aws:eks:${var.region}:${local.account_id}:nodegroup/platform-*",
          "arn:aws:logs:${var.region}:${local.account_id}:log-group:/aws/eks/platform-*",
          "arn:aws:secretsmanager:${var.region}:${local.account_id}:secret:platform-*",
        ]
      },
      {
        # Key IDs are generated, so the keys cannot be named in advance. Reading
        # a key's policy does not allow using the key.
        Sid      = "ReadKeyMetadata"
        Effect   = "Allow"
        Action   = ["kms:DescribeKey", "kms:GetKeyPolicy", "kms:GetKeyRotationStatus", "kms:ListResourceTags"]
        Resource = "arn:aws:kms:${var.region}:${local.account_id}:key/*"
      },
      {
        Sid    = "ReadIam"
        Effect = "Allow"
        Action = [
          "iam:GetRole", "iam:GetRolePolicy", "iam:ListRolePolicies", "iam:ListAttachedRolePolicies",
          "iam:GetPolicy", "iam:GetPolicyVersion", "iam:GetOpenIDConnectProvider",
        ]
        Resource = [
          "arn:aws:iam::${local.account_id}:role/platform-*",
          "arn:aws:iam::${local.account_id}:policy/platform-*",
          "arn:aws:iam::${local.account_id}:oidc-provider/*",
        ]
      },
    ]
  }
}

# Read-only on purpose, with no apply counterpart: a human runs every apply, so
# CI never needs credentials that can change anything.
module "ci_plan_role" {
  source = "../modules/github-oidc-role"

  name              = "platform-infra-ci-plan"
  oidc_provider_arn = aws_iam_openid_connect_provider.github.arn

  owner         = var.github_owner
  owner_id      = var.github_owner_id
  repository    = var.github_repository
  repository_id = var.github_repository_id

  # Pull requests get a plan; main is for the scheduled drift check. GitHub does
  # not give an OIDC token to pull requests from forks.
  allowed_subjects = ["pull_request", "ref:refs/heads/main"]

  policy_json = jsonencode(local.plan_policy)
}
