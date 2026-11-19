variable "region" {
  type        = string
  description = "AWS region. The ADR picks eu-west-1; the emulator serves one region per process."
  default     = "eu-west-1"
}

variable "s3_use_path_style" {
  type        = bool
  description = "Put the bucket name in the URL path instead of the host name. Only the emulator needs this."
  default     = false
}

variable "enable_nat" {
  type        = bool
  description = "Create the NAT gateway. It bills while it exists."
  default     = true
}
