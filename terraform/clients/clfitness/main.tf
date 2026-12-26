module "chloe_leanne_fitness_site" {
  source = "../../modules/site"

  site_name   = local.site_name
  environment = var.environment

  root_domain = var.root_domain

  enable_ses = var.enable_ses

  enable_mail_from_records = true

  # Only monitors for now. Move to quarantine once a real enquiry email passes DMARC
  dmarc_policy = "none"
}
