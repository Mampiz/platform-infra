variable "name" {
  type        = string
  description = "Name of the IAM role."
}

variable "oidc_provider_arn" {
  type        = string
  description = "ARN of the cluster's IAM OIDC provider (output of the eks module)."
}

variable "oidc_issuer" {
  type        = string
  description = "Issuer of the cluster's OIDC tokens without https:// (output of the eks module)."
}

variable "namespace" {
  type        = string
  description = "Kubernetes namespace of the service account that may assume the role."
}

variable "service_account" {
  type        = string
  description = "Name of the one Kubernetes service account that may assume the role."
}

variable "policy_arns" {
  type        = list(string)
  description = "ARNs of the permission policies to attach. Keep this list as short as the workload allows."
  default     = []
}
