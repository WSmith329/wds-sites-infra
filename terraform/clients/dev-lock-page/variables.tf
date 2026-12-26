variable "environment" {
  type = string

  validation {
    condition     = var.environment != "prod"
    error_message = "Prod sites are public, so they have no lock page."
  }
}

variable "github_workspace" {
  type = string
}
