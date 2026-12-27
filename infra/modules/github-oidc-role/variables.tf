variable "name" {
  type        = string
  description = "Name of the IAM role."
}

variable "oidc_provider_arn" {
  type        = string
  description = "ARN of the IAM OIDC provider for token.actions.githubusercontent.com. One per AWS account."
}

variable "owner" {
  type        = string
  description = "GitHub user or organisation that owns the repository."
}

variable "owner_id" {
  type        = number
  description = "Numeric ID of the owner."
}

variable "repository" {
  type        = string
  description = "Repository name, without the owner."
}

variable "repository_id" {
  type        = number
  description = "Numeric ID of the repository."
}

variable "allowed_subjects" {
  type        = list(string)
  description = "Exact subject suffixes that may assume the role, for example pull_request or ref:refs/heads/main."

  validation {
    condition     = length(var.allowed_subjects) > 0 && alltrue([for s in var.allowed_subjects : !strcontains(s, "*")])
    error_message = "List at least one subject, and no wildcards: each event that gets credentials is named."
  }
}

variable "policy_json" {
  type        = string
  description = "IAM policy document with what the role may do."
}
