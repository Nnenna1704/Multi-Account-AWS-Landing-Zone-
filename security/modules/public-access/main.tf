terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

resource "aws_s3_account_public_access_block" "this" {
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  lifecycle {
    prevent_destroy = true
  }
}

output "enabled" {
  value = alltrue([
    aws_s3_account_public_access_block.this.block_public_acls,
    aws_s3_account_public_access_block.this.block_public_policy,
    aws_s3_account_public_access_block.this.ignore_public_acls,
    aws_s3_account_public_access_block.this.restrict_public_buckets,
  ])
}
