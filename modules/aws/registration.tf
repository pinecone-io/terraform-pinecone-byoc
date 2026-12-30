# Registration with Pinecone, through the pineconebyoc provider, as the user logged in to pc. Every
# cloud resource is named after the drawn name; the environment registers once its cluster exists.
resource "pineconebyoc_environment_name" "this" {
  cloud  = "aws"
  region = var.region

  lifecycle {
    # The domain's own check assumes a production name. A non-production name is longer, so this checks the
    # drawn one before anything is built and named after it.
    postcondition {
      condition     = local.pinecone_hosted || length("private.${self.name}.${var.domain}") <= 64
      error_message = "${var.domain} is too long for ${self.name}: the certificate that covers it, private.${self.name}.${var.domain}, is ${length("private.${self.name}.${var.domain}")} characters, and may not exceed 64. Use a shorter domain."
    }
  }
}

data "aws_caller_identity" "runner" {}

# On its own provider alias only so tests can run it for real: mock providers refuse ephemeral resources.
ephemeral "aws_eks_cluster_auth" "this" {
  provider = aws.eks_auth
  name     = module.cluster.cluster_name
}

resource "pineconebyoc_environment" "this" {
  cloud                      = pineconebyoc_environment_name.this.cloud
  region                     = pineconebyoc_environment_name.this.region
  environment_name           = pineconebyoc_environment_name.this.name
  org_id                     = pineconebyoc_environment_name.this.org_id
  is_public_endpoint_enabled = var.public_access_enabled
  domain                     = local.pinecone_hosted ? null : var.domain
  issuer_url                 = module.cluster.oidc_issuer_url
  deletion_protection        = var.deletion_protection

  cluster_host_wo           = module.cluster.api_endpoint
  cluster_ca_certificate_wo = module.cluster.api_ca_certificate
  cluster_token_wo          = ephemeral.aws_eks_cluster_auth.this.token
}

locals {
  # An assumed role's ARN leaves out the role's path, and looking the path up needs iam:GetRole, which the
  # runner may not have. Role names are unique in an account, so compare without the path.
  runner             = replace(data.aws_caller_identity.runner.arn, "/(:assumed-role/[^/]+)/.*$/", "$1")
  cluster_admin_arns = [for arn in var.cluster_admin_principal_arns : replace(arn, "/^arn:([^:]+):iam::([0-9]+):role/(.*/)?([^/]+)$/", "arn:$1:sts::$2:assumed-role/$4")]
}

# A warning, not a precondition: only the run that registers the environment asks the cluster for a
# proof, so later applies may run as an identity that isn't a cluster admin.
check "runner_is_cluster_admin" {
  assert {
    condition     = length(var.cluster_admin_principal_arns) == 0 || contains(local.cluster_admin_arns, local.runner)
    error_message = "${local.runner} runs Terraform but isn't in cluster_admin_principal_arns. If the environment isn't registered yet, this run asks the cluster for a proof as this identity, and fails unless it is a cluster admin. Then add its IAM role or user ARN to the list. Once the environment is registered, ignore this."
  }
}

# Pinecone hands the environment's subdomain to its zone. Only Pinecone's domain needs it.
resource "pineconebyoc_dns_delegation" "this" {
  count = local.pinecone_hosted ? 1 : 0

  org_id         = pineconebyoc_environment.this.org_id
  environment_id = pineconebyoc_environment.this.id
  subdomain      = pineconebyoc_environment.this.subdomain
  name_servers   = module.dns.name_servers
}

resource "pineconebyoc_dns_delegation_validation" "this" {
  count = local.pinecone_hosted ? 1 : 0

  fqdn         = pineconebyoc_dns_delegation.this[0].fqdn
  name_servers = pineconebyoc_dns_delegation.this[0].name_servers
}

locals {
  # ACM and PrivateLink verify names through public DNS, so they wait for whichever delegation applies.
  delegated_fqdn = coalesce(one(pineconebyoc_dns_delegation_validation.this[*].fqdn), module.dns.delegated_fqdn)
}

# A warning on every plan and apply of stage 1, so nobody installs the charts against a half-built ingress.
check "environment_dns_delegation" {
  assert {
    condition     = !local.awaiting_delegation
    error_message = "Stage 1 of 2: the environment isn't delegated under ${var.domain} yet, so it has no certificates, HTTPS listeners or PrivateLink endpoint service, and isn't ready for Helm. bootstrap_values stays null until stage 2. Add an NS record for environment_fqdn with environment_name_servers in the ${var.domain} zone, check it with dig, then set environment_dns_delegated = true in your tfvars file and apply again."
  }
}

# A round trip: Pinecone trusts the environment's ingest role, then the role may assume Pinecone's.
resource "pineconebyoc_amp_access" "this" {
  org_id            = pineconebyoc_environment.this.org_id
  environment_id    = pineconebyoc_environment.this.id
  workload_role_arn = module.addons.amp_ingest_role_arn
}

resource "aws_iam_role_policy" "amp_assume_pinecone_role" {
  name = "${var.name_prefix}-amp-allow-assume-pinecone-role-${local.slug_suffix}"
  role = module.addons.amp_ingest_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "sts:AssumeRole"
      Resource = pineconebyoc_amp_access.this.pinecone_role_arn
    }]
  })
}
