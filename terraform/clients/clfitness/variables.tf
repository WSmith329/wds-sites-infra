variable "environment" {
  type = string
}

variable "root_domain" {
  type = string
}

variable "owner_email" {
  type = string
}

variable "github_workspace" {
  type = string
}

variable "enable_ses" {
  type        = bool
  description = "Create the SES identity for root_domain. Dev and prod share it, so only one of them can manage it."
}
