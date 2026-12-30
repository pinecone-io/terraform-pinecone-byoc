# Plans that replace the cluster or a certificate. A run can't assert on the order of a plan's actions, so
# tests/replacement-order.sh reads it from these plans.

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
  mock_resource "aws_iam_role" {
    defaults = { arn = "arn:aws:iam::111122223333:role/mock" }
  }
  mock_resource "aws_launch_template" {
    defaults = { id = "lt-0123456789abcdef0" }
  }
  mock_resource "aws_eks_cluster" {
    defaults = {
      id                    = "cluster-acmecorpinc-byoc-ab12"
      endpoint              = "https://MOCK.gr7.us-east-1.eks.amazonaws.com"
      identity              = [{ oidc = [{ issuer = "https://oidc.eks.us-east-1.amazonaws.com/id/MOCK" }] }]
      certificate_authority = [{ data = "bW9jaw==" }]
      vpc_config            = { cluster_security_group_id = "sg-cluster" }
    }
  }
  mock_resource "aws_eks_node_group" {
    defaults = { version = "1.35" }
  }
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = { arn = "arn:aws:iam::111122223333:oidc-provider/mock" }
  }
  mock_resource "aws_route53_zone" {
    defaults = { zone_id = "Z0000000000000EXAMPLE", name_servers = ["ns-1.example.net", "ns-2.example.org"] }
  }
  mock_resource "aws_acm_certificate" {
    defaults = { arn = "arn:aws:acm:us-east-1:111122223333:certificate/mock", status = "ISSUED" }
  }
  mock_resource "aws_acm_certificate_validation" {
    defaults = { certificate_arn = "arn:aws:acm:us-east-1:111122223333:certificate/mock" }
  }
  mock_resource "aws_lb" {
    defaults = { arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:loadbalancer/app/mock/0123456789abcdef" }
  }
  mock_resource "aws_lb_target_group" {
    defaults = { arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:targetgroup/mock/0123456789abcdef" }
  }
  mock_resource "aws_lb_listener" {
    defaults = { arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:listener/app/mock/0123456789abcdef/0123456789abcdef" }
  }
  mock_data "aws_caller_identity" {
    defaults = {
      arn = "arn:aws:sts::111122223333:assumed-role/installer/session"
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
      api_url     = "https://api.pinecone.example"
      gcp_project = "production-pinecone"
      subdomain   = "aws-us-east-1-ab12"
      org_name    = "Acme Corp, Inc."
    }
  }
  mock_resource "pineconebyoc_dns_delegation" {
    defaults = {
      fqdn = "aws-us-east-1-ab12.byoc.pinecone.io"
    }
  }
  mock_resource "pineconebyoc_dns_delegation_validation" {
    defaults = { fqdn = "aws-us-east-1-ab12.byoc.pinecone.io" }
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

override_resource {
  target = module.ingress.aws_acm_certificate.this["public"]
  values = {
    arn    = "arn:aws:acm:us-east-1:111122223333:certificate/public"
    status = "ISSUED"
    domain_validation_options = [
      { domain_name = "*.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_0.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_0.acm-validations.aws." },
      { domain_name = "aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_1.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_1.acm-validations.aws." },
      { domain_name = "*.svc.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_2.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_2.acm-validations.aws." },
    ]
  }
}

override_resource {
  target = module.ingress.aws_acm_certificate.this["private"]
  values = {
    arn    = "arn:aws:acm:us-east-1:111122223333:certificate/private"
    status = "ISSUED"
    domain_validation_options = [
      { domain_name = "*.svc.private.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_0.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_0.acm-validations.aws." },
      { domain_name = "metrics.private.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_1.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_1.acm-validations.aws." },
      { domain_name = "prometheus.private.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_2.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_2.acm-validations.aws." },
    ]
  }
}

override_resource {
  target = module.ingress.aws_vpc_endpoint_service.this[0]
  values = {
    private_dns_name_configuration = [{ name = "_vpce", type = "TXT", value = "vpce:mock", state = "pendingVerification" }]
  }
}

variables {
  region             = "us-east-1"
  availability_zones = ["us-east-1a", "us-east-1b"]
  kubernetes_version = "1.35"
  eks_addon_versions = { kube_proxy = "v1.35.3-eksbuild.59", vpc_cni = "v1.22.4-eksbuild.8" }
  tags               = { team = "data" }
}

run "build" {
  command = apply
}

run "replace_cluster" {
  command = plan
  plan_options {
    replace = [
      module.cluster.aws_eks_cluster.this,
      pineconebyoc_environment.this,
      pineconebyoc_dns_delegation.this[0],
      pineconebyoc_dns_delegation_validation.this[0],
    ]
  }
}

run "replace_certificate" {
  command = plan
  plan_options {
    replace = [module.ingress.aws_acm_certificate.this["public"]]
  }
}
