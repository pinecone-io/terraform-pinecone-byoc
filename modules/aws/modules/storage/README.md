# Storage submodule

The data buckets the app expects, `pc-<type>-<environment slug>`, with versioning, encryption, public access blocks and lifecycle rules. `deletion_protection` keeps them on destroy. Also the storage integration role the data importer assumes, and the node role policies it needs.

Internal to [`modules/aws`](../../README.md). Not a supported interface on its own.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.11, < 2.0 |
| aws | >= 6.0, < 7.0 |

## Providers

| Name | Version |
|------|---------|
| aws | >= 6.0, < 7.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_iam_role.storage_integration](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.node_assume_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.storage_integration](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_s3_bucket.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_public_access_block.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| deletion\_protection | Keep the data buckets on destroy unless emptied: force\_destroy is its negation. | `bool` | n/a | yes |
| environment\_slug | The environment slug, <org>-byoc-<suffix>. The app derives the bucket names from it. | `string` | n/a | yes |
| name\_prefix | Prefix for role and policy names. Bucket names don't take it: the app derives them from the slug. | `string` | n/a | yes |
| node\_role\_arn | Node role ARN. Its account is the one the storage-integration role trusts. | `string` | n/a | yes |
| node\_role\_name | Node role that gets the assume-any-role policy the data importer uses. | `string` | n/a | yes |
| tags | Tags for every resource. | `map(string)` | n/a | yes |
| kms\_key\_arn | Customer KMS key for the data buckets (SSE-KMS). Null for SSE-S3. | `string` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| bucket\_names | Data bucket names by type. |
| storage\_integration\_role\_arn | Role the data importer assumes to read customer buckets. |
<!-- END_TF_DOCS -->
