locals {
  # The values the app reads, under the app's own keys, plus module_version. A key changes only with
  # the app. The chart adds the environment slug, which it derives itself.
  pinecone_contract = {
    # The drawn name's, not the environment's: the chart derives the slug from it, and an organization renamed
    # in between would no longer match the buckets.
    org_name                         = pineconebyoc_environment_name.this.org_name
    cloud                            = "aws"
    region                           = var.region
    global_env                       = local.global_env
    subdomain                        = local.environment_name
    domain                           = var.domain
    availability_zones               = var.availability_zones
    certificate_arn                  = lookup(module.ingress.certificate_arns, "public", null)
    dns_zone_id                      = module.dns.zone_id
    private_endpoint_certificate_arn = lookup(module.ingress.certificate_arns, "public", null)
    aws_k8s_version                  = var.kubernetes_version
    aws_ec2_iam_role_arn             = module.cluster.node_role_arn
    aws_subnet_ids                   = module.network.zone_ordered_private_subnet_ids
    image_registry                   = local.image_registry
    gcp_project                      = pineconebyoc_environment.this.gcp_project
    aws_storage_integration_role_arn = module.storage.storage_integration_role_arn
    customer_tags                    = var.tags
    public_access_enabled            = var.public_access_enabled
    external_dns_role_arn            = module.addons.role_arns["external_dns"]
    pulumi_backend_url               = module.operator.backend_url
    pulumi_secrets_provider          = module.operator.secrets_provider
    pulumi_operator_role_arn         = module.operator.operator_role_arn
    aws_amp_region                   = pineconebyoc_amp_access.this.amp_region
    aws_amp_remote_write_url         = pineconebyoc_amp_access.this.amp_remote_write_endpoint
    aws_amp_sigv4_role_arn           = pineconebyoc_amp_access.this.pinecone_role_arn
    aws_amp_ingest_role_arn          = module.addons.amp_ingest_role_arn
    base64_encoded_user_data         = module.cluster.base64_encoded_user_data
    custom_ami_id                    = var.custom_ami_id
    default_node_arch                = module.cluster.default_node_arch
    ebs_encryption                   = true
    operator_scaling_groups          = true
    module_version                   = local.module_version

    # The app requests the gateway's certificate only when this is set: the CAA records have to allow Let's Encrypt.
    gateway_certificate = "cert-manager"

    # The app takes its cluster's own tokens as its credential. It refuses to start with only some of these.
    workload_token_issuer = pineconebyoc_environment.this.issuer_url
    environment_id        = pineconebyoc_environment.this.id
    organization_id       = pineconebyoc_environment.this.org_id
  }
}

locals {
  # Pinecone's constants, the same for every BYOC environment.
  image_registry = "843333058014.dkr.ecr.us-east-1.amazonaws.com/unstable/pinecone/v4"
}
