# An environment the control plane named for a non-prod global environment, with the wiring of
# handoff.tftest.hcl. Its own file, so the environment is created under that name.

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

mock_provider "pineconebyoc" {
  mock_resource "pineconebyoc_environment_name" {
    defaults = {
      name     = "example-aws-us-east-1-ab12.byoc"
      org_name = "Acme Corp, Inc."
    }
  }
  mock_resource "pineconebyoc_environment" {
    defaults = {
      api_url     = "https://api.pinecone.example"
      gcp_project = "example-gcp-project"
      subdomain   = "example-aws-us-east-1-ab12"
      org_name    = "Acme Corp, Inc."
    }
  }
  mock_resource "pineconebyoc_dns_delegation" {
    defaults = {
      fqdn = "example-aws-us-east-1-ab12.byoc.pinecone.io"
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
  target = module.dns
  outputs = {
    zone_id      = "Z0000000000000EXAMPLE"
    name_servers = ["ns-1.example.net", "ns-2.example.org"]
    fqdn         = "example-aws-us-east-1-ab12.byoc.pinecone.io"
  }
}

override_module {
  target = module.ingress
  outputs = {
    gateway_proxy_target_groups = { private-http1 = "arn:tg/1", private-http2 = "arn:tg/2", public-http1 = "arn:tg/3", public-http2 = "arn:tg/4" }
    certificate_arns            = { public = "arn:aws:acm:us-east-1:111122223333:certificate/public", private = "arn:aws:acm:us-east-1:111122223333:certificate/private" }
    endpoint_service_name       = "com.amazonaws.vpce.us-east-1.vpce-svc-0123456789abcdef0"
    private_dns_name            = "*.private.example-aws-us-east-1-ab12.byoc.pinecone.io"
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
  tags               = { team = "data" }
}


run "a_prefixed_name_is_not_prod" {
  command = apply

  assert {
    condition     = output.bootstrap_values.cluster.env == "example" && !output.bootstrap_values.cluster.isProd && output.bootstrap_values.infraOutputs.global_env == "example"
    error_message = "The control plane's prefix names the environment's global environment, and it isn't prod."
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.gcp_project == "example-gcp-project"
    error_message = "The contract carries the GCP project the environment registered with."
  }

  assert {
    condition     = output.aws_controllers_values["aws-load-balancer-controller"].defaultTags["aws-test-apn-id"] == "pc:00000000000000000000-byoc" && !contains(keys(output.aws_controllers_values["aws-load-balancer-controller"].defaultTags), "aws-apn-id")
    error_message = "A non-prod environment carries the test partner tag."
  }
}

run "a_domain_too_long_for_the_registered_name_stops_before_anything_is_built" {
  command = plan

  variables {
    domain         = "byoc.a-rather-long-example.com"
    parent_zone_id = "Z0000000000000EXAMPLE"
  }

  expect_failures = [pineconebyoc_environment_name.this]
}
