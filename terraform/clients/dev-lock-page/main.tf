# Shared by every dev site, so deploy this before any of them.
# The page itself is resources/dev-lock-page/index.html, which the workflow uploads.

provider "aws" {
  region = "eu-west-2"
}

data "aws_caller_identity" "current" {}

data "aws_s3_bucket" "resources" {
  bucket = "${var.environment}-wds-resources"
}

# Holds a hash of each site's password, because CloudFront functions can't read Parameter Store
resource "aws_cloudfront_key_value_store" "site_passwords" {
  name    = "${var.environment}-wds-site-passwords"
  comment = "Password hashes for the ${var.environment} sites"
}

# The site module looks the store up here, because AWS has no Terraform data source for it
resource "aws_ssm_parameter" "site_passwords_arn" {
  name  = "/${var.environment}/wds-sites/password-store-arn"
  type  = "String"
  value = aws_cloudfront_key_value_store.site_passwords.arn
}

# Only the lock page is readable. The same bucket holds the email templates
resource "aws_s3_bucket_policy" "lock_page" {
  bucket = data.aws_s3_bucket.resources.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontReadLockPage"
        Effect = "Allow"

        Principal = {
          Service = "cloudfront.amazonaws.com"
        }

        Action = "s3:GetObject"

        Resource = "${data.aws_s3_bucket.resources.arn}/dev-lock-page/*"

        Condition = {
          ArnLike = {
            "AWS:SourceArn" = "arn:aws:cloudfront::${data.aws_caller_identity.current.account_id}:distribution/*"
          }
        }
      }
    ]
  })
}
