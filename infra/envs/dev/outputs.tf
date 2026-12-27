output "cluster_name" {
  description = "Name of the EKS cluster, for aws eks update-kubeconfig."
  value       = module.eks.cluster_name
}

output "region" {
  description = "Region of the environment."
  value       = var.region
}

output "external_secrets_role_arn" {
  description = "IAM role for the external-secrets service account."
  value       = module.external_secrets_role.role_arn
}

output "llm_gateway_secret_name" {
  description = "Secrets Manager name that scripts/seed-secrets.sh writes to."
  value       = aws_secretsmanager_secret.llm_gateway.name
}
