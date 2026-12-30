# Add-ons submodule

IAM roles for the in-cluster components (IRSA), with the role names, service accounts and trusts they expect: the load balancer controller, cluster-autoscaler, EBS CSI, external-dns, the app's AZ rebalance job, AMP ingest, and the chart's stack cleanup Job. Also the EBS CSI managed add-on. The load balancer controller's IAM policy is versioned with the controllers chart.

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
| [aws_eks_addon.ebs_csi](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_iam_role.irsa](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy.cluster_autoscaler](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.external_dns](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.load_balancer_controller](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy.stack_cleanup](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [aws_iam_role_policy_attachment.ebs_csi](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| aws\_controllers\_namespace | Namespace of the controllers release, where the load balancer controller and cluster-autoscaler run. | `string` | n/a | yes |
| cluster\_name | Cluster name, read through the node groups so the EBS CSI add-on has nodes to become active on. | `string` | n/a | yes |
| ebs\_csi\_addon\_version | Pinned version of the EBS CSI managed add-on. | `string` | n/a | yes |
| environment\_slug | The environment slug, <org>-byoc-<suffix>. Its last four characters suffix role names. | `string` | n/a | yes |
| name\_prefix | Prefix for resource names. | `string` | n/a | yes |
| oidc\_issuer | Issuer host and path, without https://. | `string` | n/a | yes |
| oidc\_provider\_arn | IAM OIDC provider of the cluster. | `string` | n/a | yes |
| operator\_state\_bucket\_arn | The operator's Stack state bucket. The chart's stack cleanup may list and delete under .pulumi/ only. | `string` | n/a | yes |
| tags | Tags for every resource, and for the volumes the EBS CSI driver creates. | `map(string)` | n/a | yes |
| zone\_id | The environment's zone, which external-dns and cert-manager write to. | `string` | n/a | yes |
| stack\_cleanup\_service\_account | namespace:name of the chart's stack cleanup Job. | `string` | `"pc-control-plane:pinecone-byoc-stack-cleanup"` | no |

## Outputs

| Name | Description |
|------|-------------|
| amp\_ingest\_role\_arn | The workload role Pinecone's AMP access trusts. |
| amp\_ingest\_role\_name | The workload role's name, for the policy that lets it assume Pinecone's role. |
| load\_balancer\_controller\_role\_arn | The controller's role, read through its policy so the controller never starts without it. |
| role\_arns | IRSA role ARNs by component. |
| stack\_cleanup\_role\_arn | The stack cleanup's role, read through its policy so the Job never runs without it. |
<!-- END_TF_DOCS -->
