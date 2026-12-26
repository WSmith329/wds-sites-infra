resource "aws_ses_domain_identity" "main" {
  count = var.enable_ses ? 1 : 0

  domain = var.root_domain
}

resource "aws_ses_domain_dkim" "main" {
  count = var.enable_ses ? 1 : 0

  domain = aws_ses_domain_identity.main[0].domain
}

resource "aws_route53_record" "ses_verification" {
  count = var.enable_ses ? 1 : 0

  zone_id = data.aws_route53_zone.site.zone_id
  name    = "_amazonses.${var.root_domain}"
  type    = "TXT"
  ttl     = 600

  records = [
    aws_ses_domain_identity.main[0].verification_token
  ]
}

resource "aws_route53_record" "ses_dkim" {
  count = var.enable_ses ? 3 : 0

  zone_id = data.aws_route53_zone.site.zone_id

  name = "${aws_ses_domain_dkim.main[0].dkim_tokens[count.index]}._domainkey.${var.root_domain}"
  type = "CNAME"
  ttl  = 600

  records = [
    "${aws_ses_domain_dkim.main[0].dkim_tokens[count.index]}.dkim.amazonses.com"
  ]
}

resource "aws_ses_domain_mail_from" "main" {
  count = var.enable_ses ? 1 : 0

  domain           = aws_ses_domain_identity.main[0].domain
  mail_from_domain = "mail.${var.root_domain}"

  # SES looks for these records, so create them first
  depends_on = [
    aws_route53_record.ses_mail_from_mx,
    aws_route53_record.ses_mail_from_spf
  ]
}

# Sends bounces back to SES. This isn't an inbox
resource "aws_route53_record" "ses_mail_from_mx" {
  count = local.create_mail_from_records ? 1 : 0

  zone_id = data.aws_route53_zone.site.zone_id
  name    = "mail.${var.root_domain}"
  type    = "MX"
  ttl     = 600

  records = ["10 feedback-smtp.${var.aws_region}.amazonses.com"]
}

resource "aws_route53_record" "ses_mail_from_spf" {
  count = local.create_mail_from_records ? 1 : 0

  zone_id = data.aws_route53_zone.site.zone_id
  name    = "mail.${var.root_domain}"
  type    = "TXT"
  ttl     = 600

  records = ["v=spf1 include:amazonses.com ~all"]
}

resource "aws_route53_record" "dmarc" {
  count = var.enable_ses && var.dmarc_policy != null ? 1 : 0

  zone_id = data.aws_route53_zone.site.zone_id
  name    = "_dmarc.${var.root_domain}"
  type    = "TXT"
  ttl     = 600

  records = ["v=DMARC1; p=${var.dmarc_policy};"]
}

# Keep existing clients' state when SES became optional
moved {
  from = aws_ses_domain_identity.main
  to   = aws_ses_domain_identity.main[0]
}

moved {
  from = aws_ses_domain_dkim.main
  to   = aws_ses_domain_dkim.main[0]
}

moved {
  from = aws_route53_record.ses_verification
  to   = aws_route53_record.ses_verification[0]
}

moved {
  from = aws_ses_domain_mail_from.main
  to   = aws_ses_domain_mail_from.main[0]
}
