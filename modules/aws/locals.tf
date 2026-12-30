locals {
  # The release workflow refuses a tag that doesn't match, so the contract names the code it came from.
  module_version  = "0.1.0"
  pinecone_domain = "pinecone.io"
  pinecone_hosted = var.domain == local.pinecone_domain

  # Stage 1 of a domain the customer delegates by hand: ACM and PrivateLink can't verify names until stage 2.
  awaiting_delegation = !local.pinecone_hosted && var.parent_zone_id == null && !var.environment_dns_delegated

  # The infra is named after the drawn name. What serves under the name (DNS, certificates, ingress, Helm)
  # reads it through the environment, so it waits for Pinecone to accept it.
  drawn_name       = pineconebyoc_environment_name.this.name
  environment_name = pineconebyoc_environment.this.environment_name
  env_label        = split(".", local.drawn_name)[0]
  fqdn             = "${local.environment_name}.${var.domain}"

  # The control plane prefixes a non-prod environment's name with its global environment, and a prod
  # one with nothing.
  global_env = try(regex("^([a-z]+)-aws-", local.drawn_name)[0], "prod")

  # Resource names derive from it, and the app derives the same one: the org in lowercase letters
  # and digits cut to 16, then the environment's last four characters.
  environment_slug = format("%s-byoc-%s", substr(replace(lower(pineconebyoc_environment_name.this.org_name), "/[^a-z0-9]/", ""), 0, 16), substr(local.env_label, length(local.env_label) - 4, 4))
  slug_suffix      = substr(local.environment_slug, length(local.environment_slug) - 4, 4)

  apn_tag = local.global_env == "prod" ? { "aws-apn-id" = "pc:5eldspisdx06ewzohqetnxufm" } : { "aws-test-apn-id" = "pc:00000000000000000000-byoc" }
  tags    = merge(var.tags, local.apn_tag, { "pinecone:managed-by" = "terraform" })
}
