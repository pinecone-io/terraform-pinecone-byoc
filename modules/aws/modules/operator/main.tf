locals {
  slug_suffix = substr(var.environment_slug, length(var.environment_slug) - 4, 4)
  state_name  = "${var.name_prefix}-byoc-state-${var.environment_slug}"
}
