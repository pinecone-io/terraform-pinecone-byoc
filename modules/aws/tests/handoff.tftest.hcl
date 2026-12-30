# What the module hands to Helm and to Pinecone. Submodules are overridden, so these runs check
# the top-level wiring: registration, the contract and the two values objects.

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
    fqdn         = "aws-us-east-1-ab12.byoc.pinecone.io"
  }
}

override_module {
  target = module.ingress
  outputs = {
    gateway_proxy_target_groups = { private-http1 = "arn:tg/1", private-http2 = "arn:tg/2", public-http1 = "arn:tg/3", public-http2 = "arn:tg/4" }
    certificate_arns            = { public = "arn:aws:acm:us-east-1:111122223333:certificate/public", private = "arn:aws:acm:us-east-1:111122223333:certificate/private" }
    endpoint_service_name       = "com.amazonaws.vpce.us-east-1.vpce-svc-0123456789abcdef0"
    private_dns_name            = "*.private.aws-us-east-1-ab12.byoc.pinecone.io"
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


run "fqdn" {
  command = apply

  assert {
    condition     = output.fqdn == "aws-us-east-1-ab12.byoc.pinecone.io" && output.environment_name == "aws-us-east-1-ab12.byoc"
    error_message = "The FQDN is <environment_name>.<domain>."
  }
}

run "an_organization_renamed_before_the_registration_keeps_the_slug" {
  command = apply
  # Its own state, or the environment an earlier run created keeps its organization name.
  state_key = "renamed"

  override_resource {
    target = pineconebyoc_environment.this
    values = {
      api_url     = "https://api.pinecone.example"
      gcp_project = "production-pinecone"
      subdomain   = "aws-us-east-1-ab12"
      org_name    = "Renamed, Inc."
    }
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.org_name == "Acme Corp, Inc."
    error_message = "The chart derives the slug from the organization name the infrastructure is named after."
  }
}

run "environment_registers_the_drawn_name_with_the_clusters_issuer" {
  command = apply

  assert {
    condition     = pineconebyoc_environment.this.environment_name == pineconebyoc_environment_name.this.name && pineconebyoc_environment.this.issuer_url == "https://oidc.eks.us-east-1.amazonaws.com/id/MOCK"
    error_message = "The environment registers the drawn name and the cluster's full issuer URL."
  }
}

run "infra_is_reached_by_the_environments_id_and_organization" {
  command = apply

  assert {
    condition     = pineconebyoc_amp_access.this.environment_id == pineconebyoc_environment.this.id && pineconebyoc_amp_access.this.org_id == pineconebyoc_environment.this.org_id && pineconebyoc_dns_delegation.this[0].environment_id == pineconebyoc_environment.this.id && pineconebyoc_dns_delegation.this[0].org_id == pineconebyoc_environment.this.org_id
    error_message = "DNS delegation and AMP access name the environment by its id, in its organization."
  }
}

run "contract_is_the_apps_keys_plus_module_version" {
  command = apply

  assert {
    condition = toset(keys(output.bootstrap_values.infraOutputs)) == toset([
      "org_name", "cloud", "region", "global_env", "subdomain", "domain", "availability_zones",
      "certificate_arn", "dns_zone_id", "private_endpoint_certificate_arn", "aws_k8s_version", "aws_ec2_iam_role_arn",
      "aws_subnet_ids", "image_registry", "gcp_project", "aws_storage_integration_role_arn",
      "customer_tags", "public_access_enabled", "external_dns_role_arn", "pulumi_backend_url", "pulumi_secrets_provider",
      "pulumi_operator_role_arn", "aws_amp_region", "aws_amp_remote_write_url", "aws_amp_sigv4_role_arn",
      "aws_amp_ingest_role_arn", "base64_encoded_user_data", "custom_ami_id", "default_node_arch", "ebs_encryption", "operator_scaling_groups", "module_version",
      "gateway_certificate",
      "workload_token_issuer", "environment_id", "organization_id",
    ])
    error_message = "infraOutputs is the app's contract keys plus module_version, without the slug: the chart derives it, so Helm values never carry it."
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.private_endpoint_certificate_arn == output.bootstrap_values.infraOutputs.certificate_arn
    error_message = "The public certificate goes under both certificate keys."
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.aws_amp_sigv4_role_arn == "arn:aws:iam::111122223333:role/pinecone-amp-mock"
    error_message = "Registration outputs flow into the contract in the same apply."
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.image_registry == "843333058014.dkr.ecr.us-east-1.amazonaws.com/unstable/pinecone/v4"
    error_message = "Pinecone's constants are fixed, not inputs."
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.customer_tags == tomap({ team = "data" }) && output.bootstrap_values.infraOutputs.module_version == "0.1.0"
    error_message = "customer_tags holds only the customer's tags."
  }
}

run "the_app_gets_the_issuer_and_ids_it_registered_with" {
  command = apply

  assert {
    condition     = output.bootstrap_values.infraOutputs.workload_token_issuer == "https://oidc.eks.us-east-1.amazonaws.com/id/MOCK"
    error_message = "The issuer keeps its https://, as in the iss of the cluster's tokens."
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.environment_id == pineconebyoc_environment.this.id && output.bootstrap_values.infraOutputs.organization_id == pineconebyoc_environment.this.org_id
    error_message = "The app gets the registered environment's ID and organization."
  }
}

run "cert_manager_issues_the_gateways_certificate" {
  command = apply

  assert {
    condition     = output.bootstrap_values.infraOutputs.gateway_certificate == "cert-manager"
    error_message = "The app requests the gateway's certificate from cert-manager."
  }
}

run "persistent_volumes_are_encrypted" {
  command = apply

  assert {
    condition     = output.bootstrap_values.infraOutputs.ebs_encryption
    error_message = "The app's storage classes encrypt their EBS volumes."
  }
}

run "the_app_learns_it_may_create_scaling_groups" {
  command = apply

  assert {
    condition     = output.bootstrap_values.infraOutputs.operator_scaling_groups
    error_message = "The app creates its own Auto Scaling groups only on clusters with this output."
  }
}

run "bootstrap_values_carry_names_never_keys" {
  command = apply

  assert {
    condition     = toset(keys(output.bootstrap_values)) == toset(["cluster", "infraOutputs", "targetGroupBindings", "vpcId", "stackCleanup", "cpgwUrl", "externalDns"])
    error_message = "bootstrap_values has exactly the top-level keys the chart's values schema allows, and no app version: the installer sets it."
  }

  assert {
    condition     = output.bootstrap_values.stackCleanup.roleArn == "arn:aws:iam::111122223333:role/stack-cleanup"
    error_message = "The chart gets the stack cleanup's role."
  }

  assert {
    condition     = output.bootstrap_values.vpcId == "vpc-0123456789abcdef0" && !contains(keys(output.bootstrap_values), "teardown")
    error_message = "The bindings get their VPC, and no node group list: teardown reads Terraform's label on the nodes instead."
  }

  assert {
    condition     = output.bootstrap_values.cpgwUrl == "https://api.pinecone.example"
    error_message = "The refresher calls the API the environment registered with."
  }

  assert {
    condition     = output.bootstrap_values.cluster == { cloud = "aws", env = "prod", isProd = true, domain = "aws-us-east-1-ab12.byoc", region = "us-east-1", publicAccessEnabled = true }
    error_message = "pc-cluster-information as the app reads it, but the slug, which the chart derives."
  }
}

run "a_prod_name_is_prod" {
  command = apply

  assert {
    condition     = output.bootstrap_values.cluster.env == "prod" && output.bootstrap_values.cluster.isProd && output.bootstrap_values.infraOutputs.global_env == "prod"
    error_message = "An environment name without a prefix is prod."
  }

  assert {
    condition     = output.bootstrap_values.infraOutputs.gcp_project == "production-pinecone"
    error_message = "The contract carries the GCP project the environment registered with."
  }

  assert {
    condition     = output.aws_controllers_values["aws-load-balancer-controller"].defaultTags["aws-apn-id"] == "pc:5eldspisdx06ewzohqetnxufm" && !contains(keys(output.aws_controllers_values["aws-load-balancer-controller"].defaultTags), "aws-test-apn-id")
    error_message = "A prod environment carries the production partner tag."
  }
}

run "amp_round_trip_in_one_apply" {
  command = apply

  assert {
    condition     = pineconebyoc_amp_access.this.workload_role_arn == "arn:aws:iam::111122223333:role/amp-ingest" && aws_iam_role_policy.amp_assume_pinecone_role.role == "amp-ingest"
    error_message = "AMP access trusts the environment's ingest role."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.amp_assume_pinecone_role.policy).Statement[0].Resource == "arn:aws:iam::111122223333:role/pinecone-amp-mock"
    error_message = "The ingest role may assume the role AMP access returns."
  }
}

run "aws_controllers_values" {
  command = apply

  assert {
    condition     = output.aws_controllers_values["aws-load-balancer-controller"].serviceAccount.annotations["eks.amazonaws.com/role-arn"] == "arn:aws:iam::111122223333:role/lbc" && output.aws_controllers_values["cluster-autoscaler"].rbac.serviceAccount.annotations["eks.amazonaws.com/role-arn"] == "arn:aws:iam::111122223333:role/cas"
    error_message = "The controllers release gets both roles."
  }

  assert {
    condition     = output.aws_controllers_values["aws-load-balancer-controller"].defaultTags["pinecone:managed-by"] == "terraform" && output.aws_controllers_values["aws-load-balancer-controller"].defaultTags["aws-apn-id"] != null
    error_message = "Anything the controller creates carries the environment's tags."
  }
}

run "private_only_binds_private_target_groups" {
  command = apply

  variables {
    public_access_enabled = false
  }

  override_module {
    target = module.ingress
    outputs = {
      gateway_proxy_target_groups = { private-http1 = "arn:tg/1", private-http2 = "arn:tg/2" }
      certificate_arns            = { public = "arn:aws:acm:us-east-1:111122223333:certificate/public", private = "arn:aws:acm:us-east-1:111122223333:certificate/private" }
      endpoint_service_name       = "com.amazonaws.vpce.us-east-1.vpce-svc-0123456789abcdef0"
      private_dns_name            = "*.private.aws-us-east-1-ab12.byoc.pinecone.io"
    }
  }

  assert {
    condition     = keys(output.bootstrap_values.targetGroupBindings) == ["private-http1", "private-http2"] && !output.bootstrap_values.cluster.publicAccessEnabled && !output.bootstrap_values.infraOutputs.public_access_enabled
    error_message = "One input makes the environment private-only, through registration, the contract and the bindings."
  }
}
