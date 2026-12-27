mock_provider "aws" {}

variables {
  name              = "ci-plan"
  oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
  owner             = "octo"
  owner_id          = 11
  repository        = "infra"
  repository_id     = 22
  allowed_subjects  = ["pull_request", "ref:refs/heads/main"]
  policy_json       = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
}

run "trusts_only_the_listed_events_of_this_repository" {
  command = plan

  assert {
    condition = jsondecode(aws_iam_role.this.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:sub"] == [
      "repo:octo@11/infra@22:pull_request",
      "repo:octo@11/infra@22:ref:refs/heads/main",
    ]
    error_message = "The subject must name the repository by immutable ID and the exact event."
  }

  assert {
    condition     = keys(jsondecode(aws_iam_role.this.assume_role_policy).Statement[0].Condition) == ["StringEquals"]
    error_message = "The trust policy must not use pattern matching."
  }

  assert {
    condition     = jsondecode(aws_iam_role.this.assume_role_policy).Statement[0].Condition.StringEquals["token.actions.githubusercontent.com:aud"] == "sts.amazonaws.com"
    error_message = "Tokens minted for another audience must be refused."
  }
}

run "refuses_wildcards" {
  command = plan

  variables {
    allowed_subjects = ["ref:refs/heads/*"]
  }

  expect_failures = [var.allowed_subjects]
}
