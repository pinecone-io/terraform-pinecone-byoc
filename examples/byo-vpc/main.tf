module "pinecone_byoc" {
  # Outside this repository, pin a release instead:
  # source  = "pinecone-io/byoc/pinecone//modules/aws"
  # version = "0.1.0"
  source = "../../modules/aws"

  providers = {
    aws          = aws
    aws.eks_auth = aws.eks_auth
  }

  region                               = var.region
  availability_zones                   = var.availability_zones
  public_access_enabled                = var.public_access_enabled
  endpoint_allowed_principals          = var.endpoint_allowed_principals
  cluster_endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs
  cluster_admin_principal_arns         = var.cluster_admin_principal_arns
  tags                                 = var.tags
  deletion_protection                  = var.deletion_protection
  domain                               = var.domain
  parent_zone_id                       = var.parent_zone_id
  environment_dns_delegated            = var.environment_dns_delegated
  existing_network                     = var.existing_network
  existing_vpc                         = var.existing_vpc
  cidr_block                           = var.cidr_block
  kubernetes_version                   = var.kubernetes_version
  node_kubernetes_version              = var.node_kubernetes_version
  eks_addon_versions                   = var.eks_addon_versions
  name_prefix                          = var.name_prefix
}
