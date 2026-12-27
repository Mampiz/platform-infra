variable "name" {
  type        = string
  description = "Prefix for the Name tag of every resource, for example platform-dev."
}

variable "cidr" {
  type        = string
  description = "IP range of the VPC. Subnets are carved out of it as /24 blocks."
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.cidr, 0))
    error_message = "cidr must be a valid IPv4 CIDR block, for example 10.0.0.0/16."
  }
}

variable "az_count" {
  type        = number
  description = "Number of availability zones to spread subnets over. EKS needs at least two."
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "enable_nat" {
  type        = bool
  description = "Create one NAT gateway so private subnets can reach the internet. It bills 0.048 USD per hour in eu-west-1 while it exists, so turn it off for tests that do not need it."
  default     = true
}
