output "ci_plan_role_arn" {
  description = "Role that GitHub Actions assumes to run terraform plan. Goes in the AWS_PLAN_ROLE_ARN repository variable."
  value       = module.ci_plan_role.role_arn
}
