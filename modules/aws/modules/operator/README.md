# Operator submodule

What the app's in-cluster operator needs: its Stack state bucket, the KMS key for Stack secrets, and its IAM role with three policies. The operator creates the database's node pools with this role. The state bucket is force-deleted on destroy, because the Stack state goes with the environment.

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
| [aws_iam_policy.operator](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_policy) | resource |
| [aws_iam_role.operator](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.node_kms](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.pass_node_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.scaling_groups](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.operator](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_kms_alias.secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.secrets](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_s3_bucket.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket) | resource |
| [aws_s3_bucket_lifecycle_configuration.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_lifecycle_configuration) | resource |
| [aws_s3_bucket_public_access_block.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_public_access_block) | resource |
| [aws_s3_bucket_server_side_encryption_configuration.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_server_side_encryption_configuration) | resource |
| [aws_s3_bucket_versioning.state](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/s3_bucket_versioning) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| environment\_slug | The environment slug, <org>-byoc-<suffix>. It names the state bucket, and its last four characters suffix other names. | `string` | n/a | yes |
| name\_prefix | Prefix for resource names. | `string` | n/a | yes |
| node\_role\_arn | ARN of the node role, the only role the operator may give its nodes. | `string` | n/a | yes |
| node\_role\_name | Node role that may use the operator's KMS key. | `string` | n/a | yes |
| oidc\_issuer | Issuer host and path, without https://. | `string` | n/a | yes |
| oidc\_provider\_arn | IAM OIDC provider of the cluster. | `string` | n/a | yes |
| region | Region of the state bucket and key, for the Stack backend URLs. | `string` | n/a | yes |
| tags | Tags for every resource. | `map(string)` | n/a | yes |
| operator\_namespace | Every service account in it may assume the operator role: the operator and its Stack workloads. | `string` | `"pulumi-kubernetes-operator"` | no |

## Outputs

| Name | Description |
|------|-------------|
| backend\_url | Stack spec.backend for the operator's Stacks. |
| kms\_key\_arn | Key that encrypts the Stacks' secrets. |
| operator\_role\_arn | Read through the policies, so the operator never starts on a role without them. |
| secrets\_provider | Stack spec.secretsProvider for the operator's Stacks. |
| state\_bucket\_arn | The Stacks' state bucket, whose stack records the chart's drain removes after the app. |
<!-- END_TF_DOCS -->
