# The three DNS shapes through the whole module. DNS and ingress are real, the other submodules overridden.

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
  mock_resource "aws_route53_zone" {
    defaults = {
      name_servers = ["ns-1.awsdns-01.org", "ns-2.awsdns-02.net"]
    }
  }
  mock_resource "aws_lb" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:loadbalancer/net/mock/0"
    }
  }
  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:targetgroup/mock/0"
    }
  }
}

mock_provider "pineconebyoc" {
  mock_resource "pineconebyoc_environment_name" {
    defaults = {
      name     = "aws-us-east-1-ab12.byoc"
      org_name = "Acme Corp, Inc."
    }
  }
  mock_resource "pineconebyoc_environment" {
    defaults = {
      api_url   = "https://api.pinecone.example"
      subdomain = "aws-us-east-1-ab12"
      org_name  = "Acme Corp, Inc."
    }
  }
  mock_resource "pineconebyoc_dns_delegation" {
    defaults = {
      fqdn = "aws-us-east-1-ab12.byoc.pinecone.io"
    }
  }
  mock_resource "pineconebyoc_amp_access" {
    defaults = {
      pinecone_role_arn         = "arn:aws:iam::111122223333:role/pinecone-amp-mock"
      amp_remote_write_endpoint = "https://aps-workspaces.us-east-1.amazonaws.com/workspaces/ws-mock/api/v1/remote_write"
      amp_region                = "us-east-1"
    }
  }
}

override_module {
  target = module.network
  outputs = {
    vpc_id                          = "vpc-0123456789abcdef0"
    public_subnet_ids               = ["subnet-pub-a", "subnet-pub-b"]
    private_subnet_ids              = ["subnet-priv-a", "subnet-priv-b"]
    zone_ordered_private_subnet_ids = ["subnet-priv-a", "subnet-priv-b"]
    node_subnet_ids                 = ["subnet-priv-a", "subnet-priv-b"]
    nat_public_ips                  = []
  }
}

override_module {
  target = module.cluster
  outputs = {
    cluster_name              = "cluster-acmecorpinc-byoc-ab12"
    nodes_ready_cluster_name  = "cluster-acmecorpinc-byoc-ab12"
    cluster_security_group_id = "sg-cluster"
    oidc_provider_arn         = "arn:aws:iam::111122223333:oidc-provider/mock"
    oidc_issuer               = "oidc.eks.us-east-1.amazonaws.com/id/MOCK"
    oidc_issuer_url           = "https://oidc.eks.us-east-1.amazonaws.com/id/MOCK"
    api_endpoint              = "https://mock.eks.example"
    api_ca_certificate        = "mock-ca"
    node_role_arn             = "arn:aws:iam::111122223333:role/pc-eks-node-ab12"
    node_role_name            = "pc-eks-node-ab12"
    base64_encoded_user_data  = null
    default_node_arch         = "arm64"
  }
}

override_module {
  target = module.addons
  outputs = {
    role_arns                         = { external_dns = "arn:aws:iam::111122223333:role/external-dns", cluster_autoscaler = "arn:aws:iam::111122223333:role/cas" }
    load_balancer_controller_role_arn = "arn:aws:iam::111122223333:role/lbc"
    amp_ingest_role_arn               = "arn:aws:iam::111122223333:role/amp-ingest"
    amp_ingest_role_name              = "amp-ingest"
    stack_cleanup_role_arn            = "arn:aws:iam::111122223333:role/stack-cleanup"
  }
}

override_module {
  target = module.storage
  outputs = {
    storage_integration_role_arn = "arn:aws:iam::111122223333:role/storage-integration"
    bucket_names                 = {}
  }
}

override_module {
  target = module.operator
  outputs = {
    backend_url       = "s3://pc-byoc-state-acmecorpinc-byoc-ab12?region=us-east-1&awssdk=v2"
    secrets_provider  = "awskms:///arn:aws:kms:us-east-1:111122223333:key/mock?region=us-east-1"
    operator_role_arn = "arn:aws:iam::111122223333:role/operator"
    state_bucket_arn  = "arn:aws:s3:::pc-byoc-state-acmecorpinc-byoc-ab12"
  }
}

variables {
  region             = "us-east-1"
  availability_zones = ["us-east-1a", "us-east-1b"]
  kubernetes_version = "1.35"
  eks_addon_versions = { kube_proxy = "v1.35.3-eksbuild.59", vpc_cni = "v1.22.4-eksbuild.8" }
  domain             = "byoc.example.com"
}


run "stage_1_waits_for_the_customer" {
  command = apply

  expect_failures = [check.environment_dns_delegation]

  assert {
    condition     = output.bootstrap_values == null
    error_message = "Stage 1 hands Helm nothing: the environment has no certificates or HTTPS listeners yet."
  }

  assert {
    condition     = module.ingress.certificate_arns == {} && output.endpoint_service_name == null
    error_message = "No certificate, and no PrivateLink name for clients, before the delegation."
  }

  assert {
    condition     = output.fqdn == "aws-us-east-1-ab12.byoc.byoc.example.com" && output.name_servers == tolist(["ns-1.awsdns-01.org", "ns-2.awsdns-02.net"])
    error_message = "Stage 1 hands on the FQDN and name servers the customer delegates to."
  }

  assert {
    condition     = length(pineconebyoc_dns_delegation.this) == 0 && pineconebyoc_environment.this.domain == "byoc.example.com"
    error_message = "The environment registers the customer's domain, which Pinecone doesn't delegate."
  }
}

run "stage_2_after_the_delegation" {
  command = plan

  variables {
    environment_dns_delegated = true
  }

  assert {
    condition     = output.bootstrap_values != null && toset(keys(module.ingress.certificate_arns)) == toset(["public", "private"])
    error_message = "Stage 2 requests the certificates and hands Helm its values."
  }
}

run "parent_zone_in_this_account_needs_no_stage" {
  command = plan

  variables {
    parent_zone_id = "Z0000000000000EXAMPLE"
  }

  assert {
    condition     = output.bootstrap_values != null && toset(keys(module.ingress.certificate_arns)) == toset(["public", "private"])
    error_message = "With the parent zone in this account the module delegates in one apply, so the flag is ignored."
  }
}

run "pinecone_domain_needs_no_stage" {
  command = plan

  variables {
    domain = "pinecone.io"
  }

  assert {
    condition     = output.bootstrap_values != null && toset(keys(module.ingress.certificate_arns)) == toset(["public", "private"])
    error_message = "Pinecone delegates pinecone.io in one apply, so the flag is ignored."
  }
}
