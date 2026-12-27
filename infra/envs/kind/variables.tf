variable "kubeconfig" {
  type        = string
  description = "Path of the kubeconfig that holds the kind context."
  default     = "~/.kube/config"
}

variable "kind_cluster" {
  type        = string
  description = "Name of the kind cluster."
  default     = "platform"
}

variable "repo_url" {
  type        = string
  description = "Git repository Argo CD reads."
  default     = "https://github.com/Mampiz/platform-infra.git"
}

variable "revision" {
  type        = string
  description = "Branch, tag or commit to deploy."
  default     = "main"
}
