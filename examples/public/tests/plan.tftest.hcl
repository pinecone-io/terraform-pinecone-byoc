# Run with -var-file=terraform.tfvars.example: plans this root as a customer would, against mock providers.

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

run "public_and_private_paths" {
  command = plan

  assert {
    condition     = toset(keys(output.bootstrap_values.targetGroupBindings)) == toset(["private-http1", "private-http2", "public-http1", "public-http2"])
    error_message = "A public environment binds gateway-proxy to both ALBs."
  }
}

run "kubernetes_api_ranges_can_be_set" {
  command = plan

  variables {
    cluster_endpoint_public_access_cidrs = ["203.0.113.0/24"]
  }

  assert {
    condition     = var.cluster_endpoint_public_access_cidrs == tolist(["203.0.113.0/24"])
    error_message = "The root takes the ranges allowed to reach the Kubernetes API."
  }
}
