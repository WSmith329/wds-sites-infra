variable "environment" {
  type = string
}

variable "root_domain" {
  type = string
}

variable "github_workspace" {
  type = string
}

variable "owner_email" {
  type = string
}

variable "enable_ses" {
  type        = bool
  description = "Create the SES identity for root_domain. Dev and prod share it if they are in one AWS account, so only one of them can create it."
}
