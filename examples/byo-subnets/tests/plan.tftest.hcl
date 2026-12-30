# Run with -var-file=terraform.tfvars.example: plans this root as a customer would, against mock providers.
# The subnets are read at plan, so the overrides stand in for the customer's.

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
  target = module.pinecone_byoc.module.network.data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa1"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1c", cidr_block = "10.0.4.0/22" }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_subnet.adopted["subnet-0aaaaaaaaaaaaaaa2"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1d", cidr_block = "10.0.8.0/22" }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_subnet.adopted["subnet-0bbbbbbbbbbbbbbb1"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1c", cidr_block = "10.0.0.0/26" }
}

override_data {
  target = module.pinecone_byoc.module.network.data.aws_subnet.adopted["subnet-0bbbbbbbbbbbbbbb2"]
  values = { vpc_id = "vpc-0123456789abcdef0", availability_zone = "us-east-1d", cidr_block = "10.0.1.0/26" }
}

run "runs_on_the_adopted_subnets" {
  command = plan

  assert {
    condition     = output.bootstrap_values.vpcId == "vpc-0123456789abcdef0" && output.bootstrap_values.infraOutputs.aws_subnet_ids == tolist(["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"])
    error_message = "The environment runs in the given VPC, on its private subnets, and the app is told so."
  }

  assert {
    condition     = toset(keys(output.bootstrap_values.targetGroupBindings)) == toset(["private-http1", "private-http2", "public-http1", "public-http2"])
    error_message = "With public subnets in two zones, the environment is public too."
  }
}
