# Plans the whole module, every submodule included, against mock providers.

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
      arn = "arn:aws:sts::111122223333:assumed-role/installer/session"
    }
  }
}

mock_provider "pineconebyoc" {}

variables {
  region             = "us-east-1"
  availability_zones = ["us-east-1a", "us-east-1b"]
  kubernetes_version = "1.35"
  eks_addon_versions = { kube_proxy = "v1.35.3-eksbuild.59", vpc_cni = "v1.22.4-eksbuild.8" }
}


run "pinecone_domain" {
  command = plan

  assert {
    condition     = length(pineconebyoc_dns_delegation.this) == 1 && length(pineconebyoc_dns_delegation_validation.this) == 1 && module.dns.delegated_fqdn != null
    error_message = "Pinecone delegates a pinecone.io environment through the provider."
  }

  assert {
    condition     = pineconebyoc_environment.this.domain == null && pineconebyoc_environment.this.is_public_endpoint_enabled
    error_message = "The environment registers Pinecone's domain as no domain."
  }
}

run "customer_domain_in_this_account" {
  command = plan

  variables {
    domain         = "byoc.example.com"
    parent_zone_id = "Z0000000000000EXAMPLE"
  }

  assert {
    condition     = length(pineconebyoc_dns_delegation.this) == 0 && pineconebyoc_environment.this.domain == "byoc.example.com"
    error_message = "A customer's domain needs no Pinecone delegation."
  }
}

run "private_only" {
  command = plan

  variables {
    public_access_enabled = false
  }

  assert {
    condition     = !pineconebyoc_environment.this.is_public_endpoint_enabled
    error_message = "The environment registers without a public endpoint."
  }
}

run "runner_outside_the_cluster_admins" {
  command = plan

  variables {
    cluster_admin_principal_arns = ["arn:aws:iam::111122223333:role/platform-admin"]
  }

  expect_failures = [check.runner_is_cluster_admin]
}

run "runner_among_the_cluster_admins" {
  command = plan

  variables {
    cluster_admin_principal_arns = ["arn:aws:iam::111122223333:role/platform-admin", "arn:aws:iam::111122223333:role/teams/platform/installer"]
  }
}

run "protected_by_default" {
  command = plan

  assert {
    condition     = pineconebyoc_environment.this.deletion_protection
    error_message = "The registration refuses to be destroyed unless the caller turns protection off."
  }
}

run "protection_off" {
  command = plan

  variables {
    deletion_protection = false
  }

  assert {
    condition     = !pineconebyoc_environment.this.deletion_protection
    error_message = "Turning protection off reaches the registration, or no teardown could start."
  }
}
