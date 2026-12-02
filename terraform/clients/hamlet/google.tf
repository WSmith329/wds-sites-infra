resource "aws_route53_record" "google_site_verification" {
  zone_id = aws_route53_zone.this.zone_id   # your hamlet zone's resource name
  name    = var.root_domain
  type    = "TXT"
  ttl     = 300
  records = ["google-site-verification=a14uft3kwv8MZ2FW8OPtamphlbbF9ulLkhDuT5RZmTE"]
}