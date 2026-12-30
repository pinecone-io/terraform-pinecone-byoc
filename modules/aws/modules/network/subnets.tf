# In a created VPC, vpc_id comes through the gateway: a public NAT gateway in these subnets needs it attached first.
resource "aws_subnet" "public" {
  for_each = local.public_zones

  vpc_id                  = local.create_vpc ? aws_internet_gateway.this[0].vpc_id : local.subnet_vpc_id
  availability_zone       = each.key
  cidr_block              = local.public_cidrs[each.key]
  map_public_ip_on_launch = local.create_vpc

  tags = merge(var.tags, {
    Name                     = "${var.name_prefix}-public-${each.key}"
    "kubernetes.io/role/elb" = "1"
  })

  lifecycle {
    precondition {
      condition     = length(local.range_clashes[local.public_cidrs[each.key]]) == 0
      error_message = "${local.public_cidrs[each.key]} (public ${each.key}) overlaps ${join(", ", local.range_clashes[local.public_cidrs[each.key]])} in ${local.existing_vpc_id}. Give a cidr_block whose subnets none of the VPC's subnets use. If that subnet is this environment's own, destroy the environment before you change its cidr_block or the order of its zones."
    }
  }
}

resource "aws_subnet" "private" {
  for_each = local.zones

  vpc_id            = local.subnet_vpc_id
  availability_zone = each.key
  cidr_block        = local.private_cidrs[each.key]

  tags = merge(var.tags, {
    Name                              = "${var.name_prefix}-private-${each.key}"
    "kubernetes.io/role/internal-elb" = "1"
  })

  lifecycle {
    precondition {
      condition     = length(local.range_clashes[local.private_cidrs[each.key]]) == 0
      error_message = "${local.private_cidrs[each.key]} (private ${each.key}) overlaps ${join(", ", local.range_clashes[local.private_cidrs[each.key]])} in ${local.existing_vpc_id}. Give a cidr_block whose subnets none of the VPC's subnets use. If that subnet is this environment's own, destroy the environment before you change its cidr_block or the order of its zones."
    }

    precondition {
      condition     = length(lookup(local.egress_candidates, each.key, {})) <= 1
      error_message = "${local.existing_vpc_id} has more than one route table egressing from ${each.key} (${join(", ", [for id, via in lookup(local.egress_candidates, each.key, {}) : "${id} via ${via}"])}). Name the one to use in existing_vpc.route_table_ids."
    }
  }
}
