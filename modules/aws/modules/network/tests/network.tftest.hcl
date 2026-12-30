mock_provider "aws" {}

variables {
  name_prefix           = "pc"
  environment_slug      = "acme-byoc-ab12"
  availability_zones    = ["us-east-1a", "us-east-1b"]
  cidr_block            = "10.0.0.0/16"
  public_access_enabled = true
  tags                  = { "pinecone:managed-by" = "terraform" }
}

run "creates_the_network" {
  command = apply

  assert {
    condition     = length(aws_vpc.this) == 1 && aws_vpc.this[0].tags["Name"] == "pc-vpc-ab12"
    error_message = "A VPC named with the slug suffix."
  }

  assert {
    condition     = aws_subnet.public["us-east-1a"].cidr_block == "10.0.0.0/20" && aws_subnet.private["us-east-1a"].cidr_block == "10.0.64.0/18" && aws_subnet.private["us-east-1b"].cidr_block == "10.0.128.0/18"
    error_message = "Subnet layout: public slot i, private four slots from 4 + 4i."
  }

  assert {
    condition     = length(aws_nat_gateway.this) == 2 && length(aws_route.private_nat) == 2
    error_message = "One NAT gateway and default route per zone."
  }

  assert {
    condition     = output.node_subnet_ids == [for zone in var.availability_zones : aws_route_table_association.private[zone].subnet_id]
    error_message = "Node groups take subnets through their NAT route association."
  }

  assert {
    condition     = alltrue([for s in aws_subnet.private : s.tags["pinecone:managed-by"] == "terraform"])
    error_message = "Every resource carries the module's tags."
  }
}

run "small_vpc_keeps_public_subnets_load_balanceable" {
  command = plan

  variables {
    cidr_block = "10.1.0.0/20"
  }

  assert {
    condition     = aws_subnet.public["us-east-1b"].cidr_block == "10.1.1.0/26" && aws_subnet.private["us-east-1b"].cidr_block == "10.1.8.0/22"
    error_message = "Below a /16, public subnets are /26."
  }
}

override_data {
  target = data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa1"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1a", cidr_block = "10.0.1.0/24" }
}

override_data {
  target = data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa2"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1b", cidr_block = "10.0.2.0/24" }
}

override_data {
  target = data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa3"]
  values = { vpc_id = "vpc-0fffffffffffffff0", availability_zone = "us-east-1a", cidr_block = "10.0.3.0/24" }
}

override_data {
  target = data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa4"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1a", cidr_block = "10.0.101.0/26" }
}

override_data {
  target = data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa5"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1b", cidr_block = "10.0.102.0/26" }
}

override_data {
  target = data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa6"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1c", cidr_block = "10.0.103.0/26" }
}

override_data {
  target = data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa7"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1b", cidr_block = "10.0.104.0/26" }
}

override_data {
  target = data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa8"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1b", cidr_block = "10.0.4.0/25" }
}

run "adopts_customer_subnets" {
  command = plan

  variables {
    public_access_enabled = false
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
    }
  }

  assert {
    condition     = length(aws_vpc.this) == 0 && length(aws_subnet.private) == 0 && length(aws_nat_gateway.this) == 0
    error_message = "Adopting subnets creates no network."
  }

  assert {
    condition     = output.vpc_id == "vpc-0123456789abcdef0" && output.node_subnet_ids == tolist(["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"])
    error_message = "The environment runs on the adopted subnets."
  }
}

run "orders_adopted_private_subnets_by_zone" {
  command = plan

  variables {
    public_access_enabled = false
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa1"]
    }
  }

  assert {
    condition     = output.zone_ordered_private_subnet_ids == tolist(["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"])
    error_message = "The subnets follow availability_zones, whatever order they were given in: the app pairs the two by position."
  }

  assert {
    condition     = output.node_subnet_ids == tolist(["subnet-0aaaaaaaaaaaaaaa2", "subnet-0aaaaaaaaaaaaaaa1"])
    error_message = "Node groups take the IDs as given, so they never wait on a subnet read."
  }
}

run "refuses_a_subnet_outside_the_vpc" {
  command = plan

  variables {
    public_access_enabled = false
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa3"]
    }
  }

  expect_failures = [output.vpc_id, output.private_subnet_ids]
}

run "refuses_a_private_subnet_smaller_than_a_24" {
  command = plan

  variables {
    public_access_enabled = false
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa8"]
    }
  }

  expect_failures = [output.private_subnet_ids]
}

run "refuses_public_access_without_public_subnets" {
  command = plan

  variables {
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
    }
  }

  expect_failures = [output.public_subnet_ids]
}

run "adopts_public_subnets_in_the_zones" {
  command = plan

  variables {
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
      public_subnet_ids  = ["subnet-0aaaaaaaaaaaaaaa4", "subnet-0aaaaaaaaaaaaaaa5"]
    }
  }

  assert {
    condition     = output.public_subnet_ids == tolist(["subnet-0aaaaaaaaaaaaaaa4", "subnet-0aaaaaaaaaaaaaaa5"])
    error_message = "Public subnets in the environment's zones are adopted."
  }
}

run "refuses_a_public_subnet_outside_the_zones" {
  command = plan

  variables {
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
      public_subnet_ids  = ["subnet-0aaaaaaaaaaaaaaa4", "subnet-0aaaaaaaaaaaaaaa6"]
    }
  }

  expect_failures = [output.public_subnet_ids]
}

run "refuses_two_public_subnets_in_a_zone" {
  command = plan

  variables {
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
      public_subnet_ids  = ["subnet-0aaaaaaaaaaaaaaa4", "subnet-0aaaaaaaaaaaaaaa5", "subnet-0aaaaaaaaaaaaaaa7"]
    }
  }

  expect_failures = [output.public_subnet_ids]
}
