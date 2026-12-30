locals {
  create_vpc   = var.existing_network == null && var.existing_vpc == null
  existing_vpc = var.existing_vpc != null
  adopting     = var.existing_network != null
  slug_suffix  = substr(var.environment_slug, length(var.environment_slug) - 4, 4)
  zones        = local.adopting ? {} : { for index, zone in var.availability_zones : zone => index }
  vpc_zones    = local.create_vpc ? local.zones : {}

  # A created VPC needs public subnets for its NAT gateways. In the customer's VPC they only hold the public load balancer.
  public_route = local.create_vpc || (local.existing_vpc && var.public_access_enabled)
  public_zones = local.public_route ? local.zones : {}

  vpc_id = local.create_vpc ? aws_vpc.this[0].id : local.existing_vpc ? var.existing_vpc.vpc_id : var.existing_network.vpc_id
  # Through the CIDR association when the module makes one, so subnets in that range wait for it.
  subnet_vpc_id = local.create_vpc ? local.vpc_id : coalesce(one(aws_vpc_ipv4_cidr_block_association.existing[*].vpc_id), local.vpc_id)

  # Sixteen slots: public subnet i takes slot i, private subnet i takes four slots from 4 + 4i.
  # AWS won't load balance in less than a /27, so a public subnet is never narrower than a /26.
  vpc_prefix    = tonumber(split("/", var.cidr_block)[1])
  public_prefix = local.vpc_prefix == 16 ? 20 : 26

  public_cidrs = {
    for zone, index in local.public_zones :
    zone => "${cidrhost(cidrsubnet(var.cidr_block, 4, index), 0)}/${local.public_prefix}"
  }
  private_cidrs = {
    for zone, index in local.zones : zone => cidrsubnet(var.cidr_block, 2, index + 1)
  }
}

resource "aws_vpc" "this" {
  count = local.create_vpc ? 1 : 0

  cidr_block           = var.cidr_block
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = merge(var.tags, { Name = "${var.name_prefix}-vpc-${local.slug_suffix}" })
}

resource "aws_internet_gateway" "this" {
  count = local.create_vpc ? 1 : 0

  vpc_id = aws_vpc.this[0].id

  tags = merge(var.tags, { Name = "${var.name_prefix}-igw-${local.slug_suffix}" })
}
