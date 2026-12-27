provider "aws" {
  region              = var.region
  allowed_account_ids = [var.management_account_id]
}

provider "aws" {
  alias               = "development"
  region              = var.region
  allowed_account_ids = [var.account_ids.development]
  assume_role {
    role_arn     = "arn:aws:iam::${var.account_ids.development}:role/OrganizationAccountAccessRole"
    session_name = "landing-zone-development"
  }
}

provider "aws" {
  alias               = "staging"
  region              = var.region
  allowed_account_ids = [var.account_ids.staging]
  assume_role {
    role_arn     = "arn:aws:iam::${var.account_ids.staging}:role/OrganizationAccountAccessRole"
    session_name = "landing-zone-staging"
  }
}

provider "aws" {
  alias               = "production"
  region              = var.region
  allowed_account_ids = [var.account_ids.production]
  assume_role {
    role_arn     = "arn:aws:iam::${var.account_ids.production}:role/OrganizationAccountAccessRole"
    session_name = "landing-zone-production"
  }
}

provider "aws" {
  alias               = "archive"
  region              = var.region
  allowed_account_ids = [var.account_ids.archive]
  assume_role {
    role_arn     = "arn:aws:iam::${var.account_ids.archive}:role/OrganizationAccountAccessRole"
    session_name = "landing-zone-archive"
  }
}
