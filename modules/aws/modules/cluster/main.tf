locals {
  slug_suffix = substr(var.environment_slug, length(var.environment_slug) - 4, 4)

  node_pools = {
    for pool in var.node_pools : pool.name => merge(pool, {
      arch = can(regex("^[a-z]+[0-9]+g[a-z]*\\.", pool.instance_type)) ? "arm64" : "amd64"
    })
  }
}
