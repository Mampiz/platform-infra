variable "name" {
  type        = string
  description = "Name of the EKS cluster. Also used as a prefix for the IAM roles and the KMS key."
}

variable "cluster_version" {
  type        = string
  description = "Kubernetes minor version, for example 1.36. A version past standard support costs 0.60 USD per hour instead of 0.10, so check the EKS version calendar before choosing."
}

variable "subnet_ids" {
  type        = list(string)
  description = "Private subnets for the worker nodes and for the control plane network interfaces. Use at least two, in different zones."

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "EKS needs subnets in at least two availability zones."
  }
}

variable "public_access_cidrs" {
  type        = list(string)
  description = "Address ranges allowed to reach the public Kubernetes API endpoint, for example your own IP as 203.0.113.7/32."

  validation {
    condition     = length(var.public_access_cidrs) > 0 && !contains(var.public_access_cidrs, "0.0.0.0/0")
    error_message = "List at least one range, and never 0.0.0.0/0: that would open the API to the whole internet."
  }
}

variable "node_instance_types" {
  type        = list(string)
  description = "EC2 instance types for the worker nodes."
  default     = ["t3.medium"]
}

variable "node_capacity_type" {
  type        = string
  description = "ON_DEMAND, or SPOT for cheaper nodes that AWS can reclaim at any time."
  default     = "ON_DEMAND"

  validation {
    condition     = contains(["ON_DEMAND", "SPOT"], var.node_capacity_type)
    error_message = "node_capacity_type must be ON_DEMAND or SPOT."
  }
}

variable "node_min_size" {
  type        = number
  description = "Minimum number of worker nodes."
  default     = 1
}

variable "node_desired_size" {
  type        = number
  description = "Number of worker nodes to start with."
  default     = 2
}

variable "node_max_size" {
  type        = number
  description = "Maximum number of worker nodes."
  default     = 3
}

variable "log_retention_days" {
  type        = number
  description = "Days to keep the control plane logs in CloudWatch."
  default     = 7
}
