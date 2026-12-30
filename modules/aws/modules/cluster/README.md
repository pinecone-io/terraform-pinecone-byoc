# Cluster submodule

The EKS cluster and its base node pools: the cluster and node IAM roles, the control plane log group, the OIDC provider for workload identity, access entries for the cluster admins, a launch template and managed node group per pool, and the kube-proxy and VPC CNI add-ons. The node groups carry the `pinecone.io/managed-by: terraform` label, which the chart's teardown uses to tell base nodes from the app's.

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
| [aws_cloudwatch_log_group.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_eks_access_entry.admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_entry) | resource |
| [aws_eks_access_policy_association.admin](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_access_policy_association) | resource |
| [aws_eks_addon.kube_proxy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_eks_addon.vpc_cni](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_addon) | resource |
| [aws_eks_cluster.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_cluster) | resource |
| [aws_eks_node_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eks_node_group) | resource |
| [aws_iam_instance_profile.node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_instance_profile) | resource |
| [aws_iam_openid_connect_provider.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_openid_connect_provider) | resource |
| [aws_iam_role.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role.node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role) | resource |
| [aws_iam_role_policy_attachment.cluster](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_iam_role_policy_attachment.node](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy_attachment) | resource |
| [aws_launch_template.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/launch_template) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| cluster\_admin\_principal\_arns | IAM principals granted cluster admin through access entries. Empty falls back to creator admin. | `list(string)` | n/a | yes |
| cluster\_endpoint\_public\_access\_cidrs | IPv4 ranges that reach the Kubernetes API's public endpoint. | `list(string)` | n/a | yes |
| custom\_ami\_id | AMI for every node group, bootstrapped with nodeadm. Null for the EKS-optimized AL2023 image. | `string` | n/a | yes |
| eks\_addon\_versions | Pinned versions of the kube-proxy and VPC CNI managed add-ons. | <pre>object({<br/>    kube_proxy = string<br/>    vpc_cni    = string<br/>  })</pre> | n/a | yes |
| environment\_slug | The environment slug, <org>-byoc-<suffix>. The cluster is named cluster-<environment\_slug>, and its last four characters suffix other names. | `string` | n/a | yes |
| imds\_http\_tokens | IMDS token mode of the base node pools. | `string` | n/a | yes |
| kubernetes\_version | Control plane Kubernetes version. The node groups don't follow it. | `string` | n/a | yes |
| name\_prefix | Prefix for resource names. | `string` | n/a | yes |
| node\_pools | Managed node groups, one instance type each. | <pre>list(object({<br/>    name          = string<br/>    instance_type = string<br/>    min_size      = number<br/>    max_size      = number<br/>    desired_size  = number<br/>    disk_size_gb  = number<br/>    labels        = map(string)<br/>    taints = list(object({<br/>      key    = string<br/>      value  = string<br/>      effect = string<br/>    }))<br/>  }))</pre> | n/a | yes |
| node\_subnet\_ids | Private subnets for the node groups, read through their egress routes. | `list(string)` | n/a | yes |
| subnet\_ids | Subnets for the control plane's network interfaces. | `list(string)` | n/a | yes |
| tags | Tags for every resource, node instances and volumes included. | `map(string)` | n/a | yes |
| node\_kubernetes\_version | Kubernetes version of the base node groups. Null keeps the version they run, which EKS sets to the control plane's at creation. Ignored with a custom AMI. | `string` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| api\_ca\_certificate | PEM CA certificate of the Kubernetes API. |
| api\_endpoint | Kubernetes API URL, read once the listed admins can call it. |
| base64\_encoded\_user\_data | nodeadm user data for a custom AMI. Null without one. |
| cluster\_name | EKS cluster name, cluster-<environment\_slug>. |
| cluster\_security\_group\_id | Security group EKS creates for the control plane and managed nodes. Pods share it. |
| default\_node\_arch | Architecture of the default pool, or the first one, which hosts every binpacked workload. |
| node\_role\_arn | Node role ARN, read through its policy attachments. |
| node\_role\_name | Node role name, for the policies other submodules attach to it. |
| nodes\_ready\_cluster\_name | The cluster name read through the node groups, for add-ons whose pods need nodes to schedule on. |
| oidc\_issuer | Issuer host and path, without https://, as IAM trust conditions expect it. |
| oidc\_issuer\_url | Issuer URL with https://, as Pinecone records it. |
| oidc\_provider\_arn | IAM OIDC provider of the cluster, for IRSA trust. |
<!-- END_TF_DOCS -->
