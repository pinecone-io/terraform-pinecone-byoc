output "vpc_id" {
  description = "VPC the environment runs in."
  value       = local.vpc_id

  precondition {
    condition     = length(local.adopted_outside_vpc) == 0
    error_message = "Adopted subnets ${join(", ", local.adopted_outside_vpc)} are not in the given VPC. Every subnet must be one the cluster can use."
  }
}

output "public_subnet_ids" {
  description = "Public subnets, in availability_zones order when created. None in the customer's VPC without public access."
  value       = local.adopting ? var.existing_network.public_subnet_ids : [for zone in var.availability_zones : aws_subnet.public[zone].id if contains(keys(aws_subnet.public), zone)]

  precondition {
    condition     = !local.adopting || !var.public_access_enabled || length(distinct(local.adopted_public_zones)) >= 2
    error_message = "Public access needs adopted public subnets in at least two zones: an internet-facing load balancer refuses fewer."
  }

  precondition {
    condition     = !local.adopting || !var.public_access_enabled || length(distinct(local.adopted_public_zones)) == length(local.adopted_public_zones)
    error_message = "Adopted public subnets are in ${join(", ", local.adopted_public_zones)}. Give one per zone: a load balancer refuses two in the same zone."
  }

  # The public load balancer only reaches targets in its own zones, and the nodes run in availability_zones.
  precondition {
    condition     = !local.adopting || !var.public_access_enabled || length(setsubtract(local.adopted_public_zones, var.availability_zones)) == 0
    error_message = "Adopted public subnets are in ${join(", ", sort(setsubtract(local.adopted_public_zones, var.availability_zones)))}, outside the environment's zones (${join(", ", var.availability_zones)}), so the public load balancer would have no targets there. Give public subnets in the environment's zones."
  }
}

output "private_subnet_ids" {
  description = "Private subnets, in availability_zones order when created."
  value       = local.adopting ? var.existing_network.private_subnet_ids : [for zone in var.availability_zones : aws_subnet.private[zone].id]

  precondition {
    condition     = !local.adopting || toset(local.adopted_private_zones) == toset(var.availability_zones)
    error_message = "Adopted private subnets are in ${join(", ", distinct(local.adopted_private_zones))}, but the environment is built for ${join(", ", var.availability_zones)}. Give one per zone, or change availability_zones."
  }

  precondition {
    condition     = length(local.adopted_too_small) == 0
    error_message = "Adopted private subnets ${join(", ", local.adopted_too_small)} are smaller than a /24. Every pod takes an address from its node's subnet, so they would run out during the install. Give subnets of at least a /24, a /22 or larger to leave room to grow, or use existing_vpc to create them from a range you choose."
  }
}

# Apart from private_subnet_ids: a deferred subnet read may leave this unknown, and unknown node subnets replace the node groups.
output "zone_ordered_private_subnet_ids" {
  description = "Private subnets, in availability_zones order, adopted ones too."
  value       = local.adopting ? local.adopted_private_ids : [for zone in var.availability_zones : aws_subnet.private[zone].id]
}

output "node_subnet_ids" {
  description = "Private subnets read through their route table associations where the module makes one, so node groups placed on them join with egress."
  value = local.adopting ? var.existing_network.private_subnet_ids : [
    for zone in var.availability_zones : contains(keys(aws_route_table_association.private), zone) ? aws_route_table_association.private[zone].subnet_id : aws_subnet.private[zone].id
  ]
}

output "private_route_table_ids" {
  description = "Route table each created private subnet is associated with, by zone. A zone left out uses the VPC's main route table. Empty when subnets are adopted."
  value       = { for zone, association in aws_route_table_association.private : zone => association.route_table_id }
}

output "nat_public_ips" {
  description = "Egress addresses of the NAT gateways the module created, for allowlists. Empty in the customer's VPC or on adopted subnets."
  value       = [for zone in var.availability_zones : aws_eip.nat[zone].public_ip if contains(keys(aws_eip.nat), zone)]
}
