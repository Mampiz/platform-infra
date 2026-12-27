variable "region" {
  type        = string
  description = "AWS region of the cluster and of the state bucket."
  default     = "eu-west-1"
}

variable "state_bucket_name" {
  type        = string
  description = "Name of the state bucket, to read the outputs of infra/envs/dev."
}

variable "revision" {
  type        = string
  description = "Branch, tag or commit Argo CD follows."
  default     = "main"
}
