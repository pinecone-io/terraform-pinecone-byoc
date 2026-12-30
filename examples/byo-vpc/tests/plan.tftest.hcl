# Run with -var-file=terraform.tfvars.example: plans this root as a customer would, against mock providers.
# The VPC is read at plan, so the overrides stand in for the customer's: 10.0.0.0/16, a private subnet per
# zone on a table that leaves by a NAT gateway, and a public table to their internet gateway.

# Real, so the cluster token is presigned offline: mock providers refuse ephemeral resources.
provider "aws" {
  alias                       = "eks_auth"
  region                      = "us-east-1"
  access_key                  = "mock"
  secret_key                  = "mock"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      arn = "arn:aws:sts::111122223333:assumed-role/AWSReservedSSO_Admin_0123456789abcdef/installer"
    }
  }
}

mock_provider "pineconebyoc" {}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_vpc.existing[0]
  values = {
    cidr_block              = "10.0.0.0/16"
    cidr_block_associations = [{ association_id = "vpc-cidr-assoc-01", cidr_block = "10.0.0.0/16", state = "associated" }]
  }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_subnets.existing[0]
  values = { ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"] }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_subnet.existing["subnet-0aaaaaaaaaaaaaaa1"]
  values = { availability_zone = "us-east-1c", cidr_block = "10.0.1.0/24", tags = {} }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_subnet.existing["subnet-0aaaaaaaaaaaaaaa2"]
  values = { availability_zone = "us-east-1d", cidr_block = "10.0.2.0/24", tags = {} }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_route_tables.existing[0]
  values = { ids = ["rtb-0aaaaaaaaaaaaaaa1", "rtb-0aaaaaaaaaaaaaaa2", "rtb-0bbbbbbbbbbbbbbb1"] }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_route_table.existing["rtb-0aaaaaaaaaaaaaaa1"]
  values = {
    associations = [{ subnet_id = "subnet-0aaaaaaaaaaaaaaa1", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
    routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = "nat-0aaaaaaaaaaaaaaa1", transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
  }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_route_table.existing["rtb-0aaaaaaaaaaaaaaa2"]
  values = {
    associations = [{ subnet_id = "subnet-0aaaaaaaaaaaaaaa2", main = false, gateway_id = null, route_table_association_id = null, route_table_id = null }]
    routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = null, nat_gateway_id = "nat-0aaaaaaaaaaaaaaa2", transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
  }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_route_table.existing["rtb-0bbbbbbbbbbbbbbb1"]
  values = {
    associations = [{ main = true, subnet_id = null, gateway_id = null, route_table_association_id = null, route_table_id = null }]
    routes       = [{ cidr_block = "0.0.0.0/0", gateway_id = "igw-0123456789abcdef0", nat_gateway_id = null, transit_gateway_id = null, vpc_endpoint_id = null, network_interface_id = null, instance_id = null, core_network_arn = null, vpc_peering_connection_id = null, carrier_gateway_id = null, destination_prefix_list_id = null, egress_only_gateway_id = null, ipv6_cidr_block = null, local_gateway_id = null, odb_network_arn = null }]
  }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_internet_gateway.existing[0]
  values = { id = "igw-0123456789abcdef0" }
}

run "runs_in_the_customer_vpc" {
  command = plan

  assert {
    condition     = output.bootstrap_values.vpcId == "vpc-0123456789abcdef0" && length(output.bootstrap_values.infraOutputs.aws_subnet_ids) == 2
    error_message = "The environment runs in the given VPC, on a private subnet per zone, and the app is told so."
  }

  assert {
    condition     = toset(keys(output.bootstrap_values.targetGroupBindings)) == toset(["private-http1", "private-http2", "public-http1", "public-http2"])
    error_message = "With an internet gateway in the VPC, the environment is public too."
  }
}
