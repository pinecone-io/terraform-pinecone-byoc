# Subnets in the customer's VPC. Every read is keyed on the VPC ID or on IDs another read of it returned,
# so all of them happen at plan time and track the VPC as it is today.
data "aws_vpc" "existing" {
  count = var.existing_vpc == null ? 0 : 1

  id = var.existing_vpc.vpc_id
}

data "aws_subnets" "existing" {
  count = var.existing_vpc == null ? 0 : 1

  filter {
    name   = "vpc-id"
    values = [var.existing_vpc.vpc_id]
  }
}

data "aws_subnet" "existing" {
  for_each = toset(var.existing_vpc == null ? [] : data.aws_subnets.existing[0].ids)

  id = each.value
}

data "aws_route_tables" "existing" {
  count = var.existing_vpc == null ? 0 : 1

  vpc_id = var.existing_vpc.vpc_id
}

data "aws_route_table" "existing" {
  for_each = toset(var.existing_vpc == null ? [] : data.aws_route_tables.existing[0].ids)

  route_table_id = each.value
}

data "aws_internet_gateway" "existing" {
  count = var.existing_vpc != null && var.public_access_enabled ? 1 : 0

  filter {
    name   = "attachment.vpc-id"
    values = [var.existing_vpc.vpc_id]
  }
}

locals {
  existing_vpc_id = local.existing_vpc ? var.existing_vpc.vpc_id : ""
  named_tables    = local.existing_vpc ? var.existing_vpc.route_table_ids : {}

  # IPv6-only subnets have no IPv4 range to clash with.
  ipv4_subnets = { for id, subnet in data.aws_subnet.existing : id => subnet if coalesce(subnet.cidr_block, "-") != "-" }
  # modules/aws puts the tag on every environment's subnets.
  module_made   = { for id, subnet in local.ipv4_subnets : id => try(subnet.tags["pinecone:managed-by"], null) == "terraform" }
  their_subnets = { for id, subnet in local.ipv4_subnets : id => subnet if !local.module_made[id] }

  # A module-made subnet on the layout's range for its zone is read as this environment's, from an earlier apply.
  layout = concat([for zone, range in local.public_cidrs : "${zone} ${range}"], [for zone, range in local.private_cidrs : "${zone} ${range}"])
  other_subnets = {
    for id, subnet in local.ipv4_subnets : id => subnet
    if !(local.module_made[id] && contains(local.layout, "${subnet.availability_zone} ${subnet.cidr_block}"))
  }

  # Two ranges overlap when they agree on the bits of the shorter prefix.
  range_clashes = {
    for ours in concat(values(local.public_cidrs), values(local.private_cidrs)) : ours => [
      for id, theirs in local.other_subnets : "${theirs.cidr_block} (${id})"
      if cidrhost("${cidrhost(ours, 0)}/${min(split("/", ours)[1], split("/", theirs.cidr_block)[1])}", 0) == cidrhost("${cidrhost(theirs.cidr_block, 0)}/${min(split("/", ours)[1], split("/", theirs.cidr_block)[1])}", 0)
    ]
  }

  # An association of exactly our range is read as ours, so later plans keep the one the module made.
  vpc_ranges = local.existing_vpc ? concat(
    [data.aws_vpc.existing[0].cidr_block],
    [for a in data.aws_vpc.existing[0].cidr_block_associations : a.cidr_block if a.state == "associated" && a.cidr_block != var.cidr_block],
  ) : []
  range_covered = anytrue([
    for range in local.vpc_ranges : tonumber(split("/", range)[1]) <= local.vpc_prefix && cidrhost("${cidrhost(var.cidr_block, 0)}/${split("/", range)[1]}", 0) == cidrhost(range, 0)
  ])

  # AWS refuses an association that overlaps a range the VPC already has.
  range_overlaps = [
    for range in local.vpc_ranges : range
    if cidrhost("${cidrhost(var.cidr_block, 0)}/${min(local.vpc_prefix, split("/", range)[1])}", 0) == cidrhost("${cidrhost(range, 0)}/${min(local.vpc_prefix, split("/", range)[1])}", 0)
  ]

  # What a default route may leave by and still reach the registry. Not a peering connection, which AWS
  # routes nothing through transitively, and not an internet gateway, which is how public subnets get out.
  egress = {
    for id, table in data.aws_route_table.existing : id => one([
      for route in table.routes : try(coalesce(
        route.nat_gateway_id, route.transit_gateway_id, route.vpc_endpoint_id, route.network_interface_id,
        route.instance_id, route.core_network_arn, startswith(coalesce(route.gateway_id, "-"), "vgw-") ? route.gateway_id : null,
      ), null)
      if route.cidr_block == "0.0.0.0/0"
    ])
  }
  main_tables = [for id, table in data.aws_route_table.existing : id if anytrue([for a in table.associations : a.main])]

  # Per zone the customer didn't name, their tables that egress and serve a subnet of theirs in that zone.
  egress_candidates = {
    for zone in var.availability_zones : zone => {
      for id, table in data.aws_route_table.existing : id => local.egress[id]
      if local.egress[id] != null && length(setintersection(
        compact([for a in table.associations : a.subnet_id]),
        [for subnet_id, subnet in local.their_subnets : subnet_id if subnet.availability_zone == zone],
      )) > 0
    } if local.existing_vpc && !contains(keys(local.named_tables), zone)
  }

  # A zone left out stays on the main route table: one detected there is inherited, not associated.
  private_route_tables = merge(
    {
      for zone, candidates in local.egress_candidates : zone => keys(candidates)[0]
      if length(candidates) == 1 ? !contains(local.main_tables, keys(candidates)[0]) : false
    },
    local.named_tables,
  )
}

resource "aws_vpc_ipv4_cidr_block_association" "existing" {
  count = local.existing_vpc && !local.range_covered ? 1 : 0

  vpc_id     = var.existing_vpc.vpc_id
  cidr_block = var.cidr_block

  lifecycle {
    precondition {
      condition     = length(local.range_overlaps) == 0
      error_message = "${var.cidr_block} overlaps ${join(", ", local.range_overlaps)} of ${local.existing_vpc_id} without being inside it, and AWS refuses to associate it. Give a cidr_block inside one of the VPC's ranges, or one that overlaps none of them."
    }
  }
}

# A warning, not a failure: a more specific route of theirs may still reach the registry.
check "named_route_tables_egress" {
  assert {
    condition     = alltrue([for zone, id in local.named_tables : try(local.egress[id] != null, true)])
    error_message = "${join(", ", [for zone, id in local.named_tables : "${id}, named for ${zone}," if try(local.egress[id] == null, false)])} carries no default route a private subnet can leave by. Nodes there reach the registry only if a more specific route does."
  }
}
