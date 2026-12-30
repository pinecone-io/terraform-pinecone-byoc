# Run with -var-file=terraform.tfvars.example: plans this root as a customer would, against mock providers.
# Stage 1 of a zone elsewhere warns through a check block, which a test of this root can't expect, so
# modules/aws/tests/dns_shapes.tftest.hcl covers it.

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

run "served_under_the_customer_domain" {
  command = plan

  assert {
    condition     = output.bootstrap_values.infraOutputs.domain == "byoc.example.com"
    error_message = "The app is told the environment's domain."
  }

  assert {
    condition     = toset(keys(output.bootstrap_values.targetGroupBindings)) == toset(["private-http1", "private-http2", "public-http1", "public-http2"])
    error_message = "A custom domain changes no load balancer."
  }
}

run "zone_elsewhere_stage_2" {
  command = plan

  variables {
    parent_zone_id            = null
    environment_dns_delegated = true
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.domain == "byoc.example.com"
    error_message = "Stage 2 hands Helm its values."
  }
}

run "pinecone_domain" {
  command = plan

  variables {
    domain         = "pinecone.io"
    parent_zone_id = null
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.domain == "pinecone.io"
    error_message = "The default domain needs no stage, and Pinecone delegates it."
  }
}
