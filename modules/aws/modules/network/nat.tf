# One NAT gateway per zone: losing a zone doesn't cut the others off the registry.
resource "aws_eip" "nat" {
  for_each = local.vpc_zones

  domain = "vpc"

  tags = merge(var.tags, { Name = "${var.name_prefix}-nat-${each.key}" })
}

resource "aws_nat_gateway" "this" {
  for_each = local.vpc_zones

  allocation_id = aws_eip.nat[each.key].id
  # Through the public route, so destroy keeps the nodes' internet access until they are gone.
  subnet_id = aws_route_table_association.public[each.key].subnet_id

  tags = merge(var.tags, { Name = "${var.name_prefix}-nat-${each.key}" })
}
