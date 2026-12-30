mock_provider "aws" {}

variables {
  name_prefix         = "pc"
  environment_slug    = "acme-byoc-ab12"
  node_role_name      = "pc-eks-node-ab12"
  node_role_arn       = "arn:aws:iam::111122223333:role/pc-eks-node-ab12"
  deletion_protection = true
  tags                = {}
}

run "deletion_protected_by_default" {
  command = plan

  assert {
    condition     = toset(values(aws_s3_bucket.this)[*].bucket) == toset(["pc-data-acme-byoc-ab12", "pc-index-backups-acme-byoc-ab12", "pc-wal-acme-byoc-ab12", "pc-janitor-acme-byoc-ab12", "pc-internal-acme-byoc-ab12"])
    error_message = "The five buckets, pc-<type>-<environment slug>, which the app derives from the slug."
  }

  assert {
    condition     = alltrue([for b in aws_s3_bucket.this : b.force_destroy == false])
    error_message = "Data buckets survive destroy by default."
  }

  assert {
    condition     = jsondecode(aws_iam_role.storage_integration.assume_role_policy).Statement.Principal.AWS == "arn:aws:iam::111122223333:root"
    error_message = "The storage-integration role trusts the environment's account, read from the node role instead of a caller-identity lookup."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.node_assume_role.policy).Statement[0].Resource == "arn:aws:iam::*:role/*" && aws_iam_role_policy.node_assume_role.role == "pc-eks-node-ab12"
    error_message = "Assume-any-role on the node role, for the data importer."
  }

  assert {
    condition     = length(jsondecode(aws_iam_role_policy.node_assume_role.policy).Statement) == 1 && alltrue([for c in aws_s3_bucket_server_side_encryption_configuration.this : one(c.rule).apply_server_side_encryption_by_default[0].sse_algorithm == "AES256"])
    error_message = "SSE-S3 without a customer key."
  }
}

run "teardown_and_customer_key" {
  command = plan

  variables {
    deletion_protection = false
    kms_key_arn         = "arn:aws:kms:us-east-1:111122223333:key/mock"
  }

  assert {
    condition     = alltrue([for b in aws_s3_bucket.this : b.force_destroy])
    error_message = "deletion_protection = false lets destroy empty the buckets."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.node_assume_role.policy).Statement[1].Resource == "arn:aws:kms:us-east-1:111122223333:key/mock" && alltrue([for c in aws_s3_bucket_server_side_encryption_configuration.this : one(c.rule).apply_server_side_encryption_by_default[0].sse_algorithm == "aws:kms"])
    error_message = "A customer key switches the buckets to SSE-KMS and grants the nodes the key."
  }
}

run "plans_with_a_key_the_same_root_creates" {
  command = plan

  module {
    source = "./tests/new_kms_key"
  }
}
