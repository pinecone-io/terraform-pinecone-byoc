locals {
  slug_suffix = substr(var.environment_slug, length(var.environment_slug) - 4, 4)
  account_id  = split(":", var.node_role_arn)[4]
  partition   = split(":", var.node_role_arn)[1]

  # Always "pc-", whatever the prefix: the app derives these names from the environment slug.
  buckets = {
    for type in ["data", "index-backups", "wal", "janitor", "internal"] :
    type => trim(substr("pc-${type}-${var.environment_slug}", 0, 63), "-")
  }
}
