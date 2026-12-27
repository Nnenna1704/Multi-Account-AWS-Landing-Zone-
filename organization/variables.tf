variable "region" {
  description = "Home Region for the organization trail and archive."
  type        = string
  default     = "us-east-1"
}

variable "management_account_id" {
  description = "Expected AWS Organizations management account."
  type        = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.management_account_id))
    error_message = "Use a 12-digit AWS account ID."
  }
}

variable "account_emails" {
  description = "Four unique, reachable addresses for new member accounts."
  type = object({
    development = string
    staging     = string
    production  = string
    archive     = string
  })
  validation {
    condition = length(distinct([for email in var.account_emails : lower(trimspace(email))])) == 4 && alltrue([
      for email in var.account_emails : can(regex("^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$", email))
    ])
    error_message = "Provide four distinct email addresses without spaces."
  }
}
