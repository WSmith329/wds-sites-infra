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
