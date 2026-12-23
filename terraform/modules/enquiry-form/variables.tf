variable "site_dir" {
  type = string
}

variable "site_name" {
  type        = string
  description = "Logical name for the site (used for tagging/naming)"
}

variable "environment" {
  type = string
}

variable "api_id" {
  type = string
}

variable "execution_arn" {
  type = string
}

variable "owner_email" {
  type = string
}

variable "from_email" {
  type = string
}

variable "from_display_name" {
  type = string
  default = null
}

variable "send_receipt" {
  type        = bool
  description = "Email a receipt to the address entered in the form. Anyone can enter any address, so keep this off unless the client needs it."
  default     = false
}

variable "build_dir" {
  type = string
}
