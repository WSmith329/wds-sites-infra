variable "site_name" {
  type        = string
  description = "Logical name for the site (used for tagging/naming)"
}

variable "environment" {
  type        = string
  description = "dev or prod"
}

variable "root_domain" {
  type        = string
  description = "Primary domain (e.g. client.com or www.client.com)"
}

variable "price_class" {
  type    = string
  default = "PriceClass_100"
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "aws_region" {
  type    = string
  default = "eu-west-2"
}

variable "enable_ses" {
  type        = bool
  description = "Create the SES domain identity, DKIM and MAIL FROM for root_domain. SES identities are per account, so enable it in only one environment per domain."
  default     = true
}

variable "enable_mail_from_records" {
  type        = bool
  description = "Create the MX and SPF records that SES needs to use mail.<root_domain> as the return address. Only applies where enable_ses is true."
  default     = false
}

variable "dmarc_policy" {
  type        = string
  description = "What other providers should do with email that fails DMARC for root_domain: none, quarantine or reject. Leave as null for no DMARC record. Only applies where enable_ses is true."
  default     = null

  validation {
    condition     = var.dmarc_policy == null ? true : contains(["none", "quarantine", "reject"], var.dmarc_policy)
    error_message = "dmarc_policy must be none, quarantine or reject."
  }
}

variable "dev_password_version" {
  type        = number
  description = "Raise by 1 and redeploy to give the dev site a new password. This also logs everyone out."
  default     = 1
}
