mock_provider "aws" {
  override_data {
    target = module.network.data.aws_availability_zones.available
    values = { names = ["eu-west-1a", "eu-west-1b", "eu-west-1c"] }
  }
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::123456789012:role/mock" }
  }
  mock_resource "aws_iam_policy" {
    defaults = { arn = "arn:aws:iam::123456789012:policy/mock" }
  }
  mock_resource "aws_kms_key" {
    defaults = { arn = "arn:aws:kms:eu-west-1:123456789012:key/mock" }
  }
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = { arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.example/id/ABC" }
  }
  mock_resource "aws_secretsmanager_secret" {
    defaults = { arn = "arn:aws:secretsmanager:eu-west-1:123456789012:secret:mock" }
  }
  override_resource {
    target = module.eks.aws_eks_cluster.this
    values = {
      arn      = "arn:aws:eks:eu-west-1:123456789012:cluster/platform-dev"
      identity = [{ oidc = [{ issuer = "https://oidc.eks.example/id/ABC" }] }]
    }
  }
}

variables {
  eks_public_access_cidrs = ["203.0.113.7/32"]
}

# "apply" here creates mock objects in memory. It lets the test read values that
# only exist after creation, such as the policy built from the secret ARNs.
run "wires_the_secret_role_to_the_cluster" {
  command = apply

  assert {
    condition     = jsondecode(aws_iam_policy.read_workload_secrets.policy).Statement[0].Resource != "*"
    error_message = "The role must be limited to the workload secrets."
  }

  assert {
    condition     = toset(jsondecode(aws_iam_policy.read_workload_secrets.policy).Statement[0].Action) == toset(["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"])
    error_message = "The role must only read."
  }

  assert {
    condition     = alltrue([for s in aws_secretsmanager_secret.workload : s.recovery_window_in_days == 0])
    error_message = "A recovery window keeps the name taken and the next make up fails."
  }
}
