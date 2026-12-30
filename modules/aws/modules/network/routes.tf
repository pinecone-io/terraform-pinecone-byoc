# In the customer's VPC the module adds a table of its own that points at their gateway, rather than touching theirs.
resource "aws_route_table" "public" {
  count = local.public_route ? 1 : 0

  vpc_id = local.vpc_id

  tags = merge(var.tags, { Name = "${var.name_prefix}-public-rt" })
}

resource "aws_route" "public_internet" {
  count = local.public_route ? 1 : 0

  route_table_id         = aws_route_table.public[0].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = local.create_vpc ? aws_internet_gateway.this[0].id : data.aws_internet_gateway.existing[0].id
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route.public_internet[0].route_table_id
}

resource "aws_route_table" "private" {
  for_each = local.vpc_zones

  vpc_id = aws_vpc.this[0].id

  tags = merge(var.tags, { Name = "${var.name_prefix}-private-rt-${each.key}" })
}

resource "aws_route" "private_nat" {
  for_each = local.vpc_zones

  route_table_id         = aws_route_table.private[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this[each.key].id
}

# Through the NAT route, so node groups placed on these associations have egress before they join. In the
# customer's VPC, through their egress table, and none where the subnet stays on the main table.
resource "aws_route_table_association" "private" {
  for_each = { for zone, subnet in aws_subnet.private : zone => subnet if local.create_vpc || contains(keys(local.private_route_tables), zone) }

  subnet_id      = each.value.id
  route_table_id = local.create_vpc ? aws_route.private_nat[each.key].route_table_id : local.private_route_tables[each.key]

  lifecycle {
    precondition {
      condition     = local.create_vpc ? true : contains(data.aws_route_tables.existing[0].ids, local.private_route_tables[each.key])
      error_message = "${lookup(local.private_route_tables, each.key, "")}, named for ${each.key}, isn't a route table of ${local.existing_vpc_id}."
    }
  }
}
