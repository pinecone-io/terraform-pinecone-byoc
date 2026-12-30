locals {
  slug_suffix   = substr(var.environment_slug, length(var.environment_slug) - 4, 4)
  env_label     = split(".", var.environment_name)[0]
  wildcard_host = "*.${var.domain}"
}
