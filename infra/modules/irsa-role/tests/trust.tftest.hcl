mock_provider "aws" {}

variables {
  name              = "platform-dev-external-secrets"
  oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.eu-west-1.amazonaws.com/id/ABC"
  oidc_issuer       = "oidc.eks.eu-west-1.amazonaws.com/id/ABC"
  namespace         = "external-secrets"
  service_account   = "external-secrets"
  policy_arns       = { read = "arn:aws:iam::123456789012:policy/read-one-secret" }
}

run "trusts_exactly_one_service_account" {
  command = plan

  assert {
    condition     = jsondecode(aws_iam_role.this.assume_role_policy).Statement[0].Condition.StringEquals["oidc.eks.eu-west-1.amazonaws.com/id/ABC:sub"] == "system:serviceaccount:external-secrets:external-secrets"
    error_message = "The role must be limited to one namespace and one service account."
  }

  assert {
    condition     = jsondecode(aws_iam_role.this.assume_role_policy).Statement[0].Condition.StringEquals["oidc.eks.eu-west-1.amazonaws.com/id/ABC:aud"] == "sts.amazonaws.com"
    error_message = "The audience must be checked."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.this) == 1
    error_message = "Only the policies passed in may be attached."
  }
}
