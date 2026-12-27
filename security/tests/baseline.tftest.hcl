mock_provider "aws" {
  mock_data "aws_organizations_organization" {
    defaults = { id = "o-example123" }
  }
}
mock_provider "aws" {
  alias = "development"
}
mock_provider "aws" {
  alias = "staging"
}
mock_provider "aws" {
  alias = "production"
}
mock_provider "aws" {
  alias = "archive"
}

variables {
  region                = "us-east-1"
  management_account_id = "111111111111"
  organization_id       = "o-example123"
  account_ids = {
    development = "222222222222"
    staging     = "333333333333"
    production  = "444444444444"
    archive     = "555555555555"
  }
  ou_ids = {
    sandbox    = "ou-abcd-11111111"
    production = "ou-abcd-22222222"
    security   = "ou-abcd-33333333"
  }
}

run "member_guardrails" {
  command = plan

  assert {
    condition     = alltrue(values(output.public_access_blocked))
    error_message = "All four S3 public access settings must be enabled for every member."
  }
  assert {
    condition = alltrue([
      for key, attachment in aws_organizations_policy_attachment.baseline : attachment.target_id == var.ou_ids[key]
    ]) && length(aws_organizations_policy_attachment.baseline) == 3
    error_message = "The SCP must cover all three OUs."
  }
  assert {
    condition     = jsondecode(aws_organizations_policy.baseline.content).Statement[0].Effect == "Deny" && contains(jsondecode(aws_organizations_policy.baseline.content).Statement[0].Action, "s3:PutAccountPublicAccessBlock") && contains(jsondecode(aws_organizations_policy.baseline.content).Statement[0].Action, "organizations:LeaveOrganization")
    error_message = "Member accounts must retain public access protections and organization membership."
  }
}

run "organization_audit" {
  command = apply

  override_resource {
    target = aws_s3_bucket.audit
    values = {
      arn = "arn:aws:s3:::org-audit-555555555555-us-east-1"
      id  = "org-audit-555555555555-us-east-1"
    }
  }

  assert {
    condition     = aws_cloudtrail.organization.is_organization_trail && aws_cloudtrail.organization.is_multi_region_trail && aws_cloudtrail.organization.enable_logging && aws_cloudtrail.organization.enable_log_file_validation && aws_cloudtrail.organization.include_global_service_events
    error_message = "CloudTrail must capture organization-wide events and validate log files."
  }
  assert {
    condition     = aws_cloudtrail.organization.s3_bucket_name == output.audit_bucket && aws_s3_bucket_versioning.audit.versioning_configuration[0].status == "Enabled" && !aws_s3_bucket.audit.force_destroy
    error_message = "The trail must write to the protected, versioned archive."
  }
  assert {
    condition = alltrue([
      for statement in jsondecode(aws_s3_bucket_policy.audit.policy).Statement :
      statement.Principal.Service == "cloudtrail.amazonaws.com" && statement.Condition.StringEquals["aws:SourceArn"] == output.trail_arn
      if statement.Effect == "Allow"
    ])
    error_message = "Every delivery grant must be restricted to the management account trail."
  }
  assert {
    condition = toset(jsondecode(aws_s3_bucket_policy.audit.policy).Statement[2].Resource) == toset([
      "arn:aws:s3:::org-audit-555555555555-us-east-1/AWSLogs/111111111111/*",
      "arn:aws:s3:::org-audit-555555555555-us-east-1/AWSLogs/o-example123/*"
    ])
    error_message = "Log delivery must be confined to the management and organization prefixes."
  }
}

run "reject_management_as_member" {
  command = plan
  variables {
    account_ids = {
      development = "111111111111"
      staging     = "333333333333"
      production  = "444444444444"
      archive     = "555555555555"
    }
  }
  expect_failures = [var.account_ids]
}

run "reject_wrong_organization" {
  command = plan
  variables {
    organization_id = "o-mismatch123"
  }
  expect_failures = [aws_s3_bucket.audit]
}
