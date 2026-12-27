#########################################
#########     S3 Resources     ##########
#########################################
resource "aws_s3_bucket" "site" {
  bucket = "${local.name_prefix}-site"
  tags   = local.common_tags
}

resource "aws_s3_bucket_public_access_block" "site" {
  bucket = aws_s3_bucket.site.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "site" {
  bucket = aws_s3_bucket.site.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_ownership_controls" "site" {
  bucket = aws_s3_bucket.site.id

  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

#########################################
#####     CloudFront Resources     ######
#########################################
resource "aws_cloudfront_origin_access_control" "site" {
  name                              = local.name_prefix
  description                       = "OAC for ${var.site_name}"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

# Serve index.html for client-side routes (e.g. /enquire), which have no matching S3 object
resource "aws_cloudfront_function" "spa_rewrite" {
  name    = "${local.name_prefix}-spa-rewrite"
  comment = "Rewrite extensionless paths to /index.html"
  runtime = "cloudfront-js-2.0"
  publish = true

  key_value_store_associations = local.is_locked ? [data.aws_ssm_parameter.password_store_arn[0].insecure_value] : null

  # Dev sites check for a login first
  code = local.is_locked ? templatefile("${path.module}/functions/dev_lock.js", { site_name = var.site_name }) : <<-EOT
    function handler(event) {
      var request = event.request;
      var lastSegment = request.uri.split('/').pop();
      if (!lastSegment.includes('.')) {
        request.uri = '/index.html';
      }
      return request;
    }
  EOT

  # A locked site can't be opened until its password is in the store
  depends_on = [aws_cloudfrontkeyvaluestore_key.site_password]
}

resource "aws_cloudfront_distribution" "site" {
  enabled             = true
  comment             = "${var.site_name} ${var.environment}"
  default_root_object = "index.html"
  price_class         = var.price_class

  aliases = local.aliases

  origin {
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_id                = "s3-${local.bucket_name}"
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  dynamic "origin" {
    for_each = data.aws_s3_bucket.resources

    content {
      domain_name              = origin.value.bucket_regional_domain_name
      origin_id                = "lock-page"
      origin_access_control_id = aws_cloudfront_origin_access_control.site.id
    }
  }

  default_cache_behavior {
    target_origin_id       = "s3-${local.bucket_name}"
    viewer_protocol_policy = "redirect-to-https"

    allowed_methods = ["GET", "HEAD", "OPTIONS"]
    cached_methods  = ["GET", "HEAD"]

    compress = true

    response_headers_policy_id = one(aws_cloudfront_response_headers_policy.noindex[*].id)

    forwarded_values {
      query_string = false

      cookies {
        forward = "none"
      }
    }

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.spa_rewrite.arn
    }
  }

  dynamic "ordered_cache_behavior" {
    for_each = local.is_locked ? [1] : []

    content {
      path_pattern           = "/__lock/*"
      target_origin_id       = "lock-page"
      viewer_protocol_policy = "redirect-to-https"

      allowed_methods = ["GET", "HEAD"]
      cached_methods  = ["GET", "HEAD"]

      compress = true

      # Not cached, so a new lock page shows straight away
      min_ttl     = 0
      default_ttl = 0
      max_ttl     = 0

      response_headers_policy_id = aws_cloudfront_response_headers_policy.noindex[0].id

      forwarded_values {
        query_string = false

        cookies {
          forward = "none"
        }
      }

      function_association {
        event_type   = "viewer-request"
        function_arn = aws_cloudfront_function.spa_rewrite.arn
      }
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    acm_certificate_arn      = aws_acm_certificate_validation.site.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  tags = local.common_tags
}


#########################################
###########     Policies     ############
#########################################
resource "aws_s3_bucket_policy" "allow_cloudfront" {
  bucket = aws_s3_bucket.site.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowCloudFrontRead"
        Effect = "Allow"

        Principal = {
          Service = "cloudfront.amazonaws.com"
        }

        Action = "s3:GetObject"

        Resource = "${aws_s3_bucket.site.arn}/*"

        Condition = {
          StringEquals = {
            "AWS:SourceArn" = aws_cloudfront_distribution.site.arn
          }
        }
      }
    ]
  })
}
