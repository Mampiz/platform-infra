variable "state_bucket_name" {
  type        = string
  description = "Name of the state bucket. Bucket names are unique across all of AWS, so include something specific to the account."
}

variable "region" {
  type        = string
  description = "AWS region of the state bucket."
  default     = "eu-west-1"
}

variable "s3_use_path_style" {
  type        = bool
  description = "Put the bucket name in the URL path instead of the host name. Only the emulator needs this."
  default     = false
}
