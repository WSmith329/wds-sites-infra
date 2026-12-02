resource "aws_route53_record" "google_site_verification" {
  count   = var.environment == "prod" ? 1 : 0
  zone_id = module.hamlet_site.route53_zone_id
  name    = var.root_domain   # "hamlet-app.online"
  type    = "TXT"
  ttl     = 300
  records = ["google-site-verification=a14uft3kwv8MZ2FW8OPtamphlbbF9ulLkhDuT5RZmTE"]
}