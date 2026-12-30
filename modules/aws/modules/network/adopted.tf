# Keyed only on the customer's subnet IDs, so the read happens at plan time and plans stay clean.
data "aws_subnet" "adopted" {
  for_each = toset(var.existing_network == null ? [] : concat(var.existing_network.private_subnet_ids, var.existing_network.public_subnet_ids))

  id = each.value
}

locals {
  adopted_private_zones = local.adopting ? [for id in var.existing_network.private_subnet_ids : data.aws_subnet.adopted[id].availability_zone] : []
  # The app pairs aws_subnet_ids with availability_zones by position.
  adopted_private_ids  = local.adopting ? [for index in [for zone in var.availability_zones : index(local.adopted_private_zones, zone) if contains(local.adopted_private_zones, zone)] : var.existing_network.private_subnet_ids[index]] : []
  adopted_public_zones = local.adopting ? [for id in var.existing_network.public_subnet_ids : data.aws_subnet.adopted[id].availability_zone] : []
  # Every pod takes an address from its node's subnet, and a new environment already uses about 200 in each.
  adopted_too_small   = local.adopting ? [for id in var.existing_network.private_subnet_ids : "${id} (${data.aws_subnet.adopted[id].cidr_block})" if !can(regex("/(1[6-9]|2[0-4])$", data.aws_subnet.adopted[id].cidr_block))] : []
  adopted_outside_vpc = local.adopting ? [for id, subnet in data.aws_subnet.adopted : id if subnet.vpc_id != var.existing_network.vpc_id] : []
}
