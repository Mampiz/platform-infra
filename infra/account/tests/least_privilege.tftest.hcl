mock_provider "aws" {
  override_data {
    target = data.aws_caller_identity.current
    values = { account_id = "123456789012" }
  }
}

variables {
  state_bucket_name = "state-test"
}

run "ci_role_cannot_change_anything" {
  command = plan

  assert {
    condition = alltrue(flatten([
      for s in local.plan_policy.Statement : [
        for a in s.Action : can(regex(":(Get|List|Describe)", a))
      ]
    ]))
    error_message = "The CI role may only hold Get, List and Describe actions."
  }

  assert {
    condition = !anytrue(flatten([
      for s in local.plan_policy.Statement : [
        for a in s.Action : a == "secretsmanager:GetSecretValue" || endswith(a, ":*")
      ]
    ]))
    error_message = "The CI role must not read secret values or hold a whole service."
  }
}
