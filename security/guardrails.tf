module "development" {
  source    = "./modules/public-access"
  providers = { aws = aws.development }
}

module "staging" {
  source    = "./modules/public-access"
  providers = { aws = aws.staging }
}

module "production" {
  source    = "./modules/public-access"
  providers = { aws = aws.production }
}

module "archive" {
  source    = "./modules/public-access"
  providers = { aws = aws.archive }
}

resource "aws_organizations_policy" "baseline" {
  name        = "ProtectMemberAccounts"
  description = "Keep S3 account-level public access blocks in place and prevent members from leaving."
  type        = "SERVICE_CONTROL_POLICY"
  content = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "ProtectOrganizationBaseline"
      Effect   = "Deny"
      Action   = ["s3:PutAccountPublicAccessBlock", "organizations:LeaveOrganization"]
      Resource = "*"
    }]
  })
}

resource "aws_organizations_policy_attachment" "baseline" {
  for_each  = var.ou_ids
  policy_id = aws_organizations_policy.baseline.id
  target_id = each.value

  # Configure all four accounts before the SCP blocks changes to those settings.
  depends_on = [module.development, module.staging, module.production, module.archive]
}

output "public_access_blocked" {
  value = {
    development = module.development.enabled
    staging     = module.staging.enabled
    production  = module.production.enabled
    archive     = module.archive.enabled
  }
}
