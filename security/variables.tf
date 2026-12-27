variable "region" {
  type = string
}
variable "management_account_id" {
  type = string
}
variable "organization_id" {
  type = string
}
variable "ou_ids" {
  type = object({
    sandbox    = string
    production = string
    security   = string
  })
  validation {
    condition     = alltrue([for id in var.ou_ids : can(regex("^ou-[a-z0-9]+-[a-z0-9]+$", id))]) && length(distinct(values(var.ou_ids))) == 3
    error_message = "Supply three distinct organizational unit IDs."
  }
}
variable "account_ids" {
  type = object({
    development = string
    staging     = string
    production  = string
    archive     = string
  })
  validation {
    condition     = alltrue([for id in var.account_ids : can(regex("^[0-9]{12}$", id))]) && length(distinct(concat([var.management_account_id], values(var.account_ids)))) == 5
    error_message = "Use four distinct 12-digit member IDs, separate from management."
  }
}
