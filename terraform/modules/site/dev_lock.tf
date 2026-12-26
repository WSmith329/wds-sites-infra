# Keeps dev sites behind a password. None of this exists in prod.

locals {
  is_locked = var.environment != "prod"
}

resource "random_password" "site" {
  count = local.is_locked ? 1 : 0

  length  = 20
  special = false

  keepers = {
    version = var.dev_password_version
  }
}

# Where to look the password up to share it
resource "aws_ssm_parameter" "site_password" {
  count = local.is_locked ? 1 : 0

  name        = "/${var.environment}/wds-sites/${var.site_name}/password"
  description = "Password for https://${local.domain_name}"
  type        = "SecureString"
  value       = random_password.site[0].result
  tags        = local.common_tags
}

# Created by the dev-lock-page stack
data "aws_ssm_parameter" "password_store_arn" {
  count = local.is_locked ? 1 : 0

  name = "/${var.environment}/wds-sites/password-store-arn"
}

resource "aws_cloudfrontkeyvaluestore_key" "site_password" {
  count = local.is_locked ? 1 : 0

  key_value_store_arn = data.aws_ssm_parameter.password_store_arn[0].insecure_value
  key                 = var.site_name
  value               = sha256(random_password.site[0].result)
}

data "aws_s3_bucket" "resources" {
  count = local.is_locked ? 1 : 0

  bucket = "${var.environment}-wds-resources"
}

resource "aws_cloudfront_response_headers_policy" "noindex" {
  count = local.is_locked ? 1 : 0

  name = "${local.name_prefix}-noindex"

  custom_headers_config {
    items {
      header   = "X-Robots-Tag"
      value    = "noindex"
      override = true
    }
  }
}
