output "role_arn" {
  description = "ARN of the role. Put it in the eks.amazonaws.com/role-arn annotation of the service account."
  value       = aws_iam_role.this.arn
}
