provider "aws" {
  region              = var.region
  allowed_account_ids = [var.management_account_id]
  default_tags {
    tags = { ManagedBy = "Terraform", Project = "aws-landing-zone" }
  }
}

resource "aws_organizations_organization" "this" {
  feature_set                   = "ALL"
  enabled_policy_types          = ["SERVICE_CONTROL_POLICY"]
  aws_service_access_principals = ["cloudtrail.amazonaws.com"]

  lifecycle {
    prevent_destroy = true
  }
}

locals {
  units = {
    sandbox    = "Sandbox"
    production = "Production"
    security   = "Security"
  }
  accounts = {
    development = { name = "Development", unit = "sandbox" }
    staging     = { name = "Staging", unit = "sandbox" }
    production  = { name = "Production", unit = "production" }
    archive     = { name = "Log Archive", unit = "security" }
  }
}

resource "aws_organizations_organizational_unit" "this" {
  for_each  = local.units
  name      = each.value
  parent_id = aws_organizations_organization.this.roots[0].id
}

resource "aws_organizations_account" "this" {
  for_each          = local.accounts
  name              = each.value.name
  email             = var.account_emails[each.key]
  parent_id         = aws_organizations_organizational_unit.this[each.value.unit].id
  role_name         = "OrganizationAccountAccessRole"
  close_on_deletion = false
  tags              = { Environment = each.key }

  lifecycle {
    prevent_destroy = true
  }
}

output "landing_zone" {
  description = "Inputs for the security configuration. Export with terraform output -json landing_zone."
  value = {
    region                = var.region
    management_account_id = var.management_account_id
    organization_id       = aws_organizations_organization.this.id
    account_ids           = { for key, account in aws_organizations_account.this : key => account.id }
    ou_ids                = { for key, unit in aws_organizations_organizational_unit.this : key => unit.id }
  }
}
