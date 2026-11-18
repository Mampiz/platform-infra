variable "region" {
  type        = string
  description = "AWS region. The emulator serves one region per process."
  default     = "us-east-1"
}

variable "vpc_cidr" {
  type        = string
  description = "IP range of the VPC. Subnets are carved out of it as /24s."
  default     = "10.0.0.0/16"
}
