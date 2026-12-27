mock_provider "aws" {}

variables {
  management_account_id = "111111111111"
  account_emails = {
    development = "dev@example.com"
    staging     = "staging@example.com"
    production  = "prod@example.com"
    archive     = "logs@example.com"
  }
}

run "organization_layout" {
  command = plan

  override_resource {
    target = aws_organizations_organization.this
    values = { roots = [{ id = "r-abcd" }] }
  }

  assert {
    condition     = aws_organizations_organization.this.feature_set == "ALL" && contains(aws_organizations_organization.this.enabled_policy_types, "SERVICE_CONTROL_POLICY") && contains(aws_organizations_organization.this.aws_service_access_principals, "cloudtrail.amazonaws.com")
    error_message = "The organization must enable SCPs and CloudTrail trusted access."
  }

  assert {
    condition     = length(aws_organizations_account.this) == 4 && length(aws_organizations_organizational_unit.this) == 3
    error_message = "Expected four member accounts in three OUs."
  }

  assert {
    condition = alltrue([
      for key, account in aws_organizations_account.this : account.email == var.account_emails[key] && !account.close_on_deletion
    ])
    error_message = "Check account email mapping and closure settings."
  }
}

run "account_placement" {
  command = apply

  override_resource {
    target = aws_organizations_organization.this
    values = { roots = [{ id = "r-abcd" }] }
  }

  override_resource {
    target = aws_organizations_organizational_unit.this["sandbox"]
    values = { id = "ou-abcd-00000001" }
  }

  override_resource {
    target = aws_organizations_organizational_unit.this["production"]
    values = { id = "ou-abcd-00000002" }
  }

  override_resource {
    target = aws_organizations_organizational_unit.this["security"]
    values = { id = "ou-abcd-00000003" }
  }

  assert {
    condition     = aws_organizations_account.this["development"].parent_id == output.landing_zone.ou_ids.sandbox && aws_organizations_account.this["staging"].parent_id == output.landing_zone.ou_ids.sandbox && aws_organizations_account.this["production"].parent_id == output.landing_zone.ou_ids.production && aws_organizations_account.this["archive"].parent_id == output.landing_zone.ou_ids.security
    error_message = "Account placement must match the exported organizational units."
  }
}

run "reject_duplicate_emails" {
  command = plan
  variables {
    account_emails = {
      development = "dev@example.com"
      staging     = "DEV@example.com"
      production  = "prod@example.com"
      archive     = "logs@example.com"
    }
  }
  expect_failures = [var.account_emails]
}

run "reject_invalid_management_id" {
  command = plan
  variables {
    management_account_id = "123"
  }
  expect_failures = [var.management_account_id]
}
