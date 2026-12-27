variable "region" {
  type        = string
  description = "AWS region the CI role may read."
  default     = "eu-west-1"
}

variable "state_bucket_name" {
  type        = string
  description = "Name of the state bucket created by infra/bootstrap. The CI role may read the states in it."
}

variable "github_owner" {
  type        = string
  description = "GitHub owner of this repository."
  default     = "Mampiz"
}

variable "github_owner_id" {
  type        = number
  description = "Numeric ID of the GitHub owner."
  default     = 105724382
}

variable "github_repository" {
  type        = string
  description = "Name of this repository on GitHub."
  default     = "platform-infra"
}

variable "github_repository_id" {
  type        = number
  description = "Numeric ID of this repository. It changes if the repository is deleted and created again."
  default     = 1463162288
}
