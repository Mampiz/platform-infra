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

variable "enable_budget" {
  type        = bool
  description = "Create the monthly cost budget. Turn it off for the emulator, which has no budgets service."
  default     = true
}

variable "budget_limit_usd" {
  type        = number
  description = "Monthly spending limit in USD that the alerts are based on."
  default     = 50
}

variable "alert_email" {
  type        = string
  description = "Address that receives the budget alerts. Keep it out of Git: pass it with TF_VAR_alert_email or a tfvars file."

  validation {
    condition     = can(regex("^[^@]+@[^@]+$", var.alert_email))
    error_message = "alert_email must look like an email address."
  }
}
