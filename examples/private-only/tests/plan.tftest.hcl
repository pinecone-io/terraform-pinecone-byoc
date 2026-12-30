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

run "private_path_only" {
  command = plan

  assert {
    condition     = toset(keys(output.bootstrap_values.targetGroupBindings)) == toset(["private-http1", "private-http2"])
    error_message = "A private-only environment binds gateway-proxy to the private ALB only, reached through PrivateLink."
  }

  assert {
    condition     = output.bootstrap_values.cluster.publicAccessEnabled == false
    error_message = "The chart is told the environment is private-only."
  }
}
