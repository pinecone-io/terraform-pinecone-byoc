# Subnets in the customer's VPC. The overrides stand in for their VPC: 10.0.0.0/16, a private subnet per zone
# on a table of its own that leaves by a NAT gateway, a public subnet on a table to their internet gateway,
# and a main table with no default route.

mock_provider "aws" {}

variables {
  name_prefix           = "pc"
  environment_slug      = "acme-byoc-ab12"
  availability_zones    = ["us-east-1a", "us-east-1b"]
  cidr_block            = "10.1.0.0/20"
  public_access_enabled = true
  tags                  = { "pinecone:managed-by" = "terraform" }
  existing_vpc          = { vpc_id = "vpc-0123456789abcdef0" }
}

override_data {
  target = data.aws_vpc.existing[0]
  values = {
    cidr_block              = "10.0.0.0/16"
    cidr_block_associations = [{ association_id = "vpc-cidr-assoc-01", cidr_block = "10.0.0.0/16", state = "associated" }]
  }
}

override_data {
  target = data.aws_subnets.existing[0]
  values = { ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0bbbbbbbbbbbbbbb1"] }
}

override_data {
  target = data.aws_subnet.existing["subnet-0aaaaaaaaaaaaaaa1"]
  values = { availability_zone = "us-east-1a", cidr_block = "10.0.1.0/24", tags = {} }
}

override_data {
  target = data.aws_subnet.existing["subnet-0aaaaaaaaaaaaaaa2"]
  values = { availability_zone = "us-east-1b", cidr_block = "10.0.2.0/24", tags = {} }
}

override_data {
  target = data.aws_subnet.existing["subnet-0bbbbbbbbbbbbbbb1"]
  values = { availability_zone = "us-east-1a", cidr_block = "10.0.101.0/24", tags = {} }
}

override_data {
  target = data.aws_route_tables.existing[0]
  values = { ids = ["rtb-0aaaaaaaaaaaaaaa1", "rtb-0aaaaaaaaaaaaaaa2", "rtb-0bbbbbbbbbbbbbbb1", "rtb-0ccccccccccccccc1"] }
}

override_data {
  target = data.aws_route_table.existing["rtb-0aaaaaaaaaaaaaaa1"]
  values = {
    associations = [{ subnet_id = "subnet-0aaaaaaaaaaaaaaa1", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
    routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = "nat-0aaaaaaaaaaaaaaa1", transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
  }
}

override_data {
  target = data.aws_route_table.existing["rtb-0aaaaaaaaaaaaaaa2"]
  values = {
    associations = [{ subnet_id = "subnet-0aaaaaaaaaaaaaaa2", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
    routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = "nat-0aaaaaaaaaaaaaaa2", transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
  }
}

override_data {
  target = data.aws_route_table.existing["rtb-0bbbbbbbbbbbbbbb1"]
  values = {
    associations = [{ subnet_id = "subnet-0bbbbbbbbbbbbbbb1", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
    routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = "igw-0123456789abcdef0", nat_gateway_id = null, transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
  }
}

override_data {
  target = data.aws_route_table.existing["rtb-0ccccccccccccccc1"]
  values = {
    associations = [{ main = true, subnet_id = null, gateway_id = null, route_table_association_id = null, route_table_id = null }]
    routes       = []
  }
}

override_data {
  target = data.aws_internet_gateway.existing[0]
  values = { id = "igw-0123456789abcdef0" }
}

run "subnets_in_their_vpc" {
  command = plan

  assert {
    condition     = length(aws_vpc.this) == 0 && length(aws_internet_gateway.this) == 0 && length(aws_nat_gateway.this) == 0 && length(aws_eip.nat) == 0 && length(aws_vpc_endpoint.s3) == 0
    error_message = "In their VPC the module builds no VPC, gateway, NAT or endpoint: egress is theirs."
  }

  assert {
    condition     = aws_subnet.private["us-east-1a"].cidr_block == "10.1.4.0/22" && aws_subnet.private["us-east-1b"].cidr_block == "10.1.8.0/22" && aws_subnet.public["us-east-1b"].cidr_block == "10.1.1.0/26"
    error_message = "The subnets follow the layout of a created VPC, cut from cidr_block."
  }

  assert {
    condition     = alltrue([for s in concat(values(aws_subnet.private), values(aws_subnet.public)) : s.vpc_id == "vpc-0123456789abcdef0"]) && !aws_subnet.public["us-east-1a"].map_public_ip_on_launch
    error_message = "Every subnet is in their VPC, and public ones assign no public addresses: only the load balancer goes there."
  }

  assert {
    condition     = output.vpc_id == "vpc-0123456789abcdef0" && output.nat_public_ips == []
    error_message = "The environment runs in their VPC, with no NAT of ours."
  }
}

run "range_not_covered_is_associated" {
  command = plan

  assert {
    condition     = length(aws_vpc_ipv4_cidr_block_association.existing) == 1 && aws_vpc_ipv4_cidr_block_association.existing[0].cidr_block == "10.1.0.0/20"
    error_message = "A range none of their VPC's ranges covers is associated with it."
  }
}

run "range_covered_is_not_associated" {
  command = plan

  variables {
    cidr_block = "10.0.192.0/20"
  }

  assert {
    condition     = length(aws_vpc_ipv4_cidr_block_association.existing) == 0 && aws_subnet.private["us-east-1a"].cidr_block == "10.0.196.0/22"
    error_message = "A range inside their primary CIDR needs no association."
  }
}

run "range_covered_by_a_secondary_cidr" {
  command = plan

  variables {
    cidr_block = "100.64.16.0/20"
  }

  override_data {
    target = data.aws_vpc.existing[0]
    values = {
      cidr_block = "10.0.0.0/16"
      cidr_block_associations = [
        { association_id = "vpc-cidr-assoc-01", cidr_block = "10.0.0.0/16", state = "associated" },
        { association_id = "vpc-cidr-assoc-02", cidr_block = "100.64.0.0/16", state = "associated" },
      ]
    }
  }

  assert {
    condition     = length(aws_vpc_ipv4_cidr_block_association.existing) == 0
    error_message = "A range inside one of their secondary CIDRs needs no association."
  }
}

run "range_wider_than_one_of_theirs" {
  command = plan

  variables {
    cidr_block = "10.21.0.0/16"
  }

  override_data {
    target = data.aws_vpc.existing[0]
    values = {
      cidr_block = "10.0.0.0/16"
      cidr_block_associations = [
        { association_id = "vpc-cidr-assoc-01", cidr_block = "10.0.0.0/16", state = "associated" },
        { association_id = "vpc-cidr-assoc-02", cidr_block = "10.21.128.0/17", state = "associated" },
      ]
    }
  }

  expect_failures = [aws_vpc_ipv4_cidr_block_association.existing[0]]
}

run "our_association_is_kept_on_a_later_plan" {
  command = plan

  override_data {
    target = data.aws_vpc.existing[0]
    values = {
      cidr_block = "10.0.0.0/16"
      cidr_block_associations = [
        { association_id = "vpc-cidr-assoc-01", cidr_block = "10.0.0.0/16", state = "associated" },
        { association_id = "vpc-cidr-assoc-03", cidr_block = "10.1.0.0/20", state = "associated" },
      ]
    }
  }

  assert {
    condition     = length(aws_vpc_ipv4_cidr_block_association.existing) == 1
    error_message = "An association of exactly our range is ours, so the next plan keeps it rather than dropping it."
  }
}

run "range_clashing_with_their_subnet" {
  command = plan

  override_data {
    target = data.aws_subnets.existing[0]
    values = { ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0bbbbbbbbbbbbbbb1", "subnet-0ddddddddddddddd1"] }
  }

  override_data {
    target = data.aws_subnet.existing["subnet-0ddddddddddddddd1"]
    values = { availability_zone = "us-east-1a", cidr_block = "10.1.4.0/24", tags = {} }
  }

  expect_failures = [aws_subnet.private["us-east-1a"]]
}

run "our_own_subnets_are_no_clash" {
  command = plan

  override_data {
    target = data.aws_subnets.existing[0]
    values = { ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0bbbbbbbbbbbbbbb1", "subnet-0eeeeeeeeeeeeeee1"] }
  }

  override_data {
    target = data.aws_subnet.existing["subnet-0eeeeeeeeeeeeeee1"]
    values = { availability_zone = "us-east-1a", cidr_block = "10.1.4.0/22", tags = { "pinecone:managed-by" = "terraform" } }
  }

  assert {
    condition     = length(aws_subnet.private) == 2
    error_message = "A subnet an earlier apply made is ours: it overlaps the layout exactly and isn't a clash."
  }
}

run "range_clashing_with_another_environments_subnet" {
  command = plan

  override_data {
    target = data.aws_subnets.existing[0]
    values = { ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0bbbbbbbbbbbbbbb1", "subnet-0eeeeeeeeeeeeeee2"] }
  }

  override_data {
    target = data.aws_subnet.existing["subnet-0eeeeeeeeeeeeeee2"]
    values = { availability_zone = "us-east-1a", cidr_block = "10.1.4.0/23", tags = { "pinecone:managed-by" = "terraform" } }
  }

  expect_failures = [aws_subnet.private["us-east-1a"]]
}

run "range_of_another_environments_subnet_in_another_zone" {
  command = plan

  override_data {
    target = data.aws_subnets.existing[0]
    values = { ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0bbbbbbbbbbbbbbb1", "subnet-0eeeeeeeeeeeeeee3"] }
  }

  override_data {
    target = data.aws_subnet.existing["subnet-0eeeeeeeeeeeeeee3"]
    values = { availability_zone = "us-east-1b", cidr_block = "10.1.4.0/22", tags = { "pinecone:managed-by" = "terraform" } }
  }

  expect_failures = [aws_subnet.private["us-east-1a"]]
}

run "private_only_ignores_a_clash_in_a_public_slot" {
  command = plan

  variables {
    public_access_enabled = false
  }

  override_data {
    target = data.aws_subnets.existing[0]
    values = { ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0bbbbbbbbbbbbbbb1", "subnet-0ddddddddddddddd1"] }
  }

  override_data {
    target = data.aws_subnet.existing["subnet-0ddddddddddddddd1"]
    values = { availability_zone = "us-east-1a", cidr_block = "10.1.0.0/26", tags = {} }
  }

  assert {
    condition     = length(aws_subnet.public) == 0 && length(aws_subnet.private) == 2
    error_message = "Without public access no public subnet is laid out, so its slot may be taken."
  }
}

run "public_slot_clash_with_public_access" {
  command = plan

  override_data {
    target = data.aws_subnets.existing[0]
    values = { ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2", "subnet-0bbbbbbbbbbbbbbb1", "subnet-0ddddddddddddddd1"] }
  }

  override_data {
    target = data.aws_subnet.existing["subnet-0ddddddddddddddd1"]
    values = { availability_zone = "us-east-1a", cidr_block = "10.1.0.0/26", tags = {} }
  }

  expect_failures = [aws_subnet.public["us-east-1a"]]
}

run "one_candidate_per_zone_is_detected" {
  command = apply

  assert {
    condition     = output.private_route_table_ids == { "us-east-1a" = "rtb-0aaaaaaaaaaaaaaa1", "us-east-1b" = "rtb-0aaaaaaaaaaaaaaa2" }
    error_message = "Each private subnet is associated with the table their own subnets in its zone leave by."
  }

  assert {
    condition     = output.node_subnet_ids == [aws_route_table_association.private["us-east-1a"].subnet_id, aws_route_table_association.private["us-east-1b"].subnet_id]
    error_message = "Node groups take subnets through their association, so they join with egress."
  }
}

run "public_route_points_at_their_gateway" {
  command = apply

  assert {
    condition     = aws_route.public_internet[0].gateway_id == "igw-0123456789abcdef0" && aws_route.public_internet[0].destination_cidr_block == "0.0.0.0/0"
    error_message = "Our public table routes to their internet gateway."
  }

  assert {
    condition     = toset(keys(aws_route_table_association.public)) == toset(["us-east-1a", "us-east-1b"]) && alltrue([for a in aws_route_table_association.public : a.route_table_id == aws_route_table.public[0].id])
    error_message = "Every public subnet is on our public table, not one of theirs."
  }

  assert {
    condition     = length(output.public_subnet_ids) == 2 && length(output.private_subnet_ids) == 2
    error_message = "One public and one private subnet per zone."
  }
}

run "private_only_asks_for_no_gateway" {
  command = plan

  variables {
    public_access_enabled = false
  }

  assert {
    condition     = length(data.aws_internet_gateway.existing) == 0 && length(aws_route_table.public) == 0 && length(aws_route.public_internet) == 0 && length(aws_subnet.public) == 0
    error_message = "Without public access nothing public is created and no gateway is looked up."
  }

  assert {
    condition     = output.public_subnet_ids == []
    error_message = "No public subnets to hand on."
  }
}

run "a_gateway_no_route_uses_is_enough" {
  command = plan

  override_data {
    target = data.aws_route_table.existing["rtb-0bbbbbbbbbbbbbbb1"]
    values = {
      associations = [{ subnet_id = "subnet-0bbbbbbbbbbbbbbb1", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
      routes       = []
    }
  }

  assert {
    condition     = aws_route.public_internet[0].gateway_id == "igw-0123456789abcdef0" && length(aws_subnet.public) == 2
    error_message = "An attached gateway is enough: the module adds the route to it."
  }
}

run "two_candidates_in_a_zone" {
  command = plan

  override_data {
    target = data.aws_route_table.existing["rtb-0bbbbbbbbbbbbbbb1"]
    values = {
      associations = [{ subnet_id = "subnet-0bbbbbbbbbbbbbbb1", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
      routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = null, transit_gateway_id = "tgw-0123456789abcdef0", vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }, { cidr_block = "10.9.0.0/16", gateway_id = "igw-0123456789abcdef0", nat_gateway_id = null, transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
    }
  }

  expect_failures = [aws_subnet.private["us-east-1a"]]
}

run "two_candidates_settled_by_name" {
  command = plan

  variables {
    existing_vpc = { vpc_id = "vpc-0123456789abcdef0", route_table_ids = { "us-east-1a" = "rtb-0bbbbbbbbbbbbbbb1" } }
  }

  override_data {
    target = data.aws_route_table.existing["rtb-0bbbbbbbbbbbbbbb1"]
    values = {
      associations = [{ subnet_id = "subnet-0bbbbbbbbbbbbbbb1", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
      routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = null, transit_gateway_id = "tgw-0123456789abcdef0", vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }, { cidr_block = "10.9.0.0/16", gateway_id = "igw-0123456789abcdef0", nat_gateway_id = null, transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
    }
  }

  assert {
    condition     = aws_route_table_association.private["us-east-1a"].route_table_id == "rtb-0bbbbbbbbbbbbbbb1" && aws_route_table_association.private["us-east-1b"].route_table_id == "rtb-0aaaaaaaaaaaaaaa2"
    error_message = "A named table wins in its zone, and a zone left out of the map is still detected."
  }
}

run "egress_on_the_main_table_is_inherited" {
  command = plan

  override_data {
    target = data.aws_route_table.existing["rtb-0aaaaaaaaaaaaaaa1"]
    values = {
      associations = [{ main = true, subnet_id = null, gateway_id = null, route_table_association_id = null, route_table_id = null }, { subnet_id = "subnet-0aaaaaaaaaaaaaaa1", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
      routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = "nat-0aaaaaaaaaaaaaaa1", transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
    }
  }

  override_data {
    target = data.aws_route_table.existing["rtb-0ccccccccccccccc1"]
    values = {
      associations = []
      routes       = []
    }
  }

  assert {
    condition     = keys(aws_route_table_association.private) == ["us-east-1b"]
    error_message = "A subnet with no association of its own already uses the main table, so none is made."
  }

  assert {
    condition     = output.node_subnet_ids[0] == aws_subnet.private["us-east-1a"].id
    error_message = "A zone on the main table hands on the subnet itself."
  }
}

run "no_egress_of_theirs_leaves_the_main_table" {
  command = plan

  override_data {
    target = data.aws_route_table.existing["rtb-0aaaaaaaaaaaaaaa2"]
    values = {
      associations = [{ subnet_id = "subnet-0aaaaaaaaaaaaaaa2", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
      routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = null, transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = "pcx-0123456789abcdef0", carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
    }
  }

  assert {
    condition     = keys(aws_route_table_association.private) == ["us-east-1a"]
    error_message = "A peering connection isn't egress, so us-east-1b finds no candidate and stays on the main table."
  }
}

run "every_egress_kind_is_a_candidate" {
  command = plan

  override_data {
    target = data.aws_route_table.existing["rtb-0aaaaaaaaaaaaaaa1"]
    values = {
      associations = [{ subnet_id = "subnet-0aaaaaaaaaaaaaaa1", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
      routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = "vgw-0123456789abcdef0", nat_gateway_id = null, transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
    }
  }

  override_data {
    target = data.aws_route_table.existing["rtb-0aaaaaaaaaaaaaaa2"]
    values = {
      associations = [{ subnet_id = "subnet-0aaaaaaaaaaaaaaa2", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
      routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = null, transit_gateway_id = null, vpc_endpoint_id = "vpce-0123456789abcdef0", network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
    }
  }

  assert {
    condition     = output.private_route_table_ids == { "us-east-1a" = "rtb-0aaaaaaaaaaaaaaa1", "us-east-1b" = "rtb-0aaaaaaaaaaaaaaa2" }
    error_message = "A virtual private gateway and a Gateway Load Balancer endpoint both count as egress."
  }
}

run "named_table_outside_the_vpc" {
  command = plan

  variables {
    existing_vpc = { vpc_id = "vpc-0123456789abcdef0", route_table_ids = { "us-east-1b" = "rtb-0fffffffffffffff1" } }
  }

  expect_failures = [aws_route_table_association.private["us-east-1b"]]
}

run "named_table_without_egress_warns" {
  command = plan

  variables {
    existing_vpc = { vpc_id = "vpc-0123456789abcdef0", route_table_ids = { "us-east-1b" = "rtb-0ccccccccccccccc1" } }
  }

  expect_failures = [check.named_route_tables_egress]

  assert {
    condition     = aws_route_table_association.private["us-east-1b"].route_table_id == "rtb-0ccccccccccccccc1"
    error_message = "A named table without a default route is still used: a more specific route may reach the registry."
  }
}
