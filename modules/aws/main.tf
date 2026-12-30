module "network" {
  source = "./modules/network"

  name_prefix           = var.name_prefix
  environment_slug      = local.environment_slug
  availability_zones    = var.availability_zones
  cidr_block            = var.cidr_block
  existing_network      = var.existing_network
  existing_vpc          = var.existing_vpc
  public_access_enabled = var.public_access_enabled
  tags                  = local.tags
}

module "cluster" {
  source = "./modules/cluster"

  name_prefix                  = var.name_prefix
  environment_slug             = local.environment_slug
  kubernetes_version           = var.kubernetes_version
  node_kubernetes_version      = var.node_kubernetes_version
  eks_addon_versions           = { kube_proxy = local.eks_addon_versions.kube_proxy, vpc_cni = local.eks_addon_versions.vpc_cni }
  subnet_ids                   = concat(module.network.public_subnet_ids, module.network.private_subnet_ids)
  node_subnet_ids              = module.network.node_subnet_ids
  node_pools                   = var.node_pools
  custom_ami_id                = var.custom_ami_id
  imds_http_tokens             = var.imds_http_tokens
  cluster_admin_principal_arns = var.cluster_admin_principal_arns

  cluster_endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs

  tags = local.tags
}

module "dns" {
  source = "./modules/dns"

  fqdn           = local.fqdn
  parent_zone_id = var.parent_zone_id
  tags           = local.tags
}

module "ingress" {
  source = "./modules/ingress"

  name_prefix            = var.name_prefix
  environment_slug       = local.environment_slug
  environment_name       = local.environment_name
  domain                 = var.domain
  pinecone_hosted        = local.pinecone_hosted
  zone_id                = module.dns.zone_id
  fqdn                   = module.dns.fqdn
  delegated_fqdn         = local.delegated_fqdn
  dns_delegated          = !local.awaiting_delegation
  vpc_id                 = module.network.vpc_id
  public_subnet_ids      = module.network.public_subnet_ids
  private_subnet_ids     = module.network.private_subnet_ids
  node_security_group_id = module.cluster.cluster_security_group_id
  public_access_enabled  = var.public_access_enabled
  gateway_target_groups  = var.gateway_target_groups

  endpoint_allowed_principals = var.endpoint_allowed_principals

  tags = local.tags
}

module "addons" {
  source = "./modules/addons"

  name_prefix               = var.name_prefix
  environment_slug          = local.environment_slug
  cluster_name              = module.cluster.nodes_ready_cluster_name
  oidc_provider_arn         = module.cluster.oidc_provider_arn
  oidc_issuer               = module.cluster.oidc_issuer
  zone_id                   = module.dns.zone_id
  aws_controllers_namespace = var.aws_controllers_namespace
  ebs_csi_addon_version     = local.eks_addon_versions.ebs_csi
  operator_state_bucket_arn = module.operator.state_bucket_arn
  tags                      = local.tags
}

module "storage" {
  source = "./modules/storage"

  name_prefix         = var.name_prefix
  environment_slug    = local.environment_slug
  node_role_name      = module.cluster.node_role_name
  node_role_arn       = module.cluster.node_role_arn
  deletion_protection = var.deletion_protection
  kms_key_arn         = var.kms_key_arn
  tags                = local.tags
}

module "operator" {
  source = "./modules/operator"

  name_prefix       = var.name_prefix
  environment_slug  = local.environment_slug
  region            = var.region
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  node_role_name    = module.cluster.node_role_name
  node_role_arn     = module.cluster.node_role_arn
  tags              = local.tags
}
