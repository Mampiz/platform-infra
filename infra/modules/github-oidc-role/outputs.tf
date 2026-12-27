output "role_arn" {
  description = "ARN of the role, for the role-to-assume input of aws-actions/configure-aws-credentials."
  value       = aws_iam_role.this.arn
}
