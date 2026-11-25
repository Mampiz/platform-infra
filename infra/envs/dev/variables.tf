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

variable "eks_cluster_version" {
  type        = string
  description = "Kubernetes minor version of the EKS cluster. 1.36 is in standard support until August 2027."
  default     = "1.36"
}

variable "eks_public_access_cidrs" {
  type        = list(string)
  description = "Ranges allowed to reach the public Kubernetes API endpoint, for example your own IP as 203.0.113.7/32. Never 0.0.0.0/0."
}
