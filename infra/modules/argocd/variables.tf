variable "chart_version" {
  type        = string
  description = "Version of the argo-cd Helm chart. 10.20.14 ships Argo CD 3.6.7."
  default     = "10.20.14"
}

variable "chart_values" {
  type        = any
  description = "Values for the argo-cd chart that only one environment needs. They win over values.yaml."
  default     = {}
}

variable "apps_chart_version" {
  type        = string
  description = "Version of the argocd-apps Helm chart, which creates the root Application."
  default     = "2.0.10"
}

variable "environment" {
  type        = string
  description = "Selects gitops/platform/values-<environment>.yaml."

  validation {
    condition     = contains(["kind", "eks"], var.environment)
    error_message = "environment must be kind or eks."
  }
}

variable "repo_url" {
  type        = string
  description = "Git repository Argo CD reads the platform from."
  default     = "https://github.com/Mampiz/platform-infra.git"
}

variable "revision" {
  type        = string
  description = "Branch, tag or commit to follow. CI passes the commit under test."
  default     = "main"
}

variable "platform_values" {
  type        = any
  description = "Extra Helm values for gitops/platform, for example IAM role ARNs. Never a secret: they end up in the state and in the Application."
  default     = {}
}
