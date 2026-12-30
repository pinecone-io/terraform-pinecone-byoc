# Pinecone BYOC AWS module

Registers a Pinecone BYOC environment through the `pineconebyoc` provider and creates its
infrastructure in your AWS account: the network, DNS, the EKS cluster, the data buckets, the load
balancers, PrivateLink, and the IAM roles of the in-cluster components. Its outputs are the values of
the two Helm releases that install the platform.

The inputs and outputs of this module are the supported interface, versioned with semver. The
submodules under `modules/` are not supported on their own.

## Usage

```hcl
module "pinecone_byoc" {
  source  = "pinecone-io/byoc/pinecone//modules/aws"
  version = "0.1.0" # exact pin, so an upgrade is a reviewed diff

  region                       = "us-east-1"
  availability_zones           = ["us-east-1a", "us-east-1b"]
  cluster_admin_principal_arns = ["arn:aws:iam::111122223333:role/platform-admin"]

  providers = {
    aws          = aws
    aws.eks_auth = aws.eks_auth
  }
}

# The same region, account and identity as your aws provider.
provider "aws" {
  alias               = "eks_auth"
  region              = "us-east-1"
  allowed_account_ids = ["111122223333"]
}
```

From git, pinned to a release tag:

```hcl
source = "git::https://github.com/pinecone-io/terraform-pinecone-byoc.git//modules/aws?ref=v0.1.0"
```

The module has no provider blocks. Your root configures `aws`, pinned to the account, and
`pineconebyoc`, which acts as your `pc` login through `pc byoc`. It also passes `aws.eks_auth`, with
the same identity as `aws`.

Once the cluster exists, the provider asks it for a token that proves its issuer, and registers the
environment with it. So the identity running Terraform must administer the cluster: leave
`cluster_admin_principal_arns` empty, or list that identity. The [examples](../../examples) are
complete roots.

## Helm values

- `bootstrap_values` holds the values of the `pinecone-byoc-bootstrap` release: names, ARNs and flags only.
  The app version isn't in it: the installer sets `pineconeVersion` on the chart.
- `aws_controllers_values` holds the values of the `pinecone-byoc-aws-controllers` release.

`terraform output` reads only root outputs, so re-export these from your root, as the examples do.

## Notes

- `kubernetes_version` defaults to the version this release ships. Each release pins the kube-proxy, VPC
  CNI and EBS CSI builds for every Kubernetes minor it supports. The add-ons change only with
  `kubernetes_version` or an `eks_addon_versions` override. The base node pools keep their version.
- `public_access_enabled = false` registers the environment without a public endpoint and creates no
  public load balancer.
- Only the environment's own AWS account can connect to it over PrivateLink by default. List the other
  accounts your clients run in, `endpoint_allowed_principals = ["arn:aws:iam::<account id>:root"]`. Removing
  one stops new connections only: the ones it has last until its endpoints are deleted.
- Pinecone delegates the default domain, pinecone.io. For your own domain, set `parent_zone_id` to a
  Route 53 zone in the same account, or delegate by hand between two applies. See the
  [custom-domain example](../../examples/custom-domain).
- The module creates a VPC by default. `existing_vpc` creates subnets in your VPC from `cidr_block`, and
  `existing_network` uses your subnets. See the [byo-vpc](../../examples/byo-vpc) and
  [byo-subnets](../../examples/byo-subnets) examples.
- The app's EBS persistent volumes are encrypted with the account's default EBS key for the region. If that
  is your own KMS key, its key policy must allow `kms:Decrypt`, `kms:DescribeKey`, `kms:Encrypt`,
  `kms:GenerateDataKey*`, `kms:ReEncrypt*`, and `kms:CreateGrant` with the condition
  `kms:GrantIsForAWSResource: true`, for these roles:
  - `<name_prefix>-ebs-csi-<suffix>`, after the apply and before the Helm install. The suffix is the last four
    characters of the cluster's name. Without it the volumes stay Pending.
  - `AWSServiceRoleForAutoScaling`, before the first apply, if the account also encrypts new EBS volumes by
    default. The nodes' disks then use the same key. See
    [AWS's key policy requirements](https://docs.aws.amazon.com/autoscaling/ec2/userguide/key-policy-requirements-EBS-encryption.html).
- The Kubernetes API's public endpoint is open to any address by default, with `public_access_enabled = false`
  too. Set `cluster_endpoint_public_access_cidrs` to the ranges Terraform and Helm run from to limit it.
- Set `availability_zones`, `cidr_block`, `existing_vpc`'s VPC, and `existing_network`'s VPC and private subnets
  once. Once the cluster exists, a plan that changes them fails, with `deletion_protection` off too. To change
  them, destroy the environment and install a new one.
- What `parent_zone_id`, `cluster_admin_principal_arns`, `existing_vpc` and `existing_network` name must exist
  before the plan, because the plan depends on them. If the same root creates them, apply those first with
  `-target`.
- Emptying `cluster_admin_principal_arns` after the cluster exists leaves nobody with cluster admin.
- Set `region`, `domain`, `public_access_enabled` and `name_prefix` once. A new `region` needs new
  `availability_zones`, so its plan fails too.
- **Warning:** changing `domain` or `public_access_enabled` registers the environment again, under the same
  name but with a new ID. The cluster and its data stay, but the running app keeps using the old ID, which
  Pinecone no longer knows, until it is reconfigured with the new `bootstrap_values`.
- If a destroy stops with `DependencyViolation` on a subnet, a network interface may be left in it. Delete the
  interfaces that are `available` and tagged `cluster.k8s.amazonaws.com/name = <cluster name>` and
  `eks:eni:owner = amazon-vpc-cni`. Then delete the cluster's `eks-cluster-sg-<cluster name>-*` security group
  if it is still there, and destroy again.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.11, < 2.0 |
| aws | >= 6.0, < 7.0 |
| pineconebyoc | >= 0.3.0 |

## Providers

| Name | Version |
|------|---------|
| aws | >= 6.0, < 7.0 |
| pineconebyoc | >= 0.3.0 |
| terraform | n/a |

## Modules

| Name | Source | Version |
|------|--------|---------|
| addons | ./modules/addons | n/a |
| cluster | ./modules/cluster | n/a |
| dns | ./modules/dns | n/a |
| ingress | ./modules/ingress | n/a |
| network | ./modules/network | n/a |
| operator | ./modules/operator | n/a |
| storage | ./modules/storage | n/a |

## Resources

| Name | Type |
|------|------|
| [aws_iam_role_policy.amp_assume_pinecone_role](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/iam_role_policy) | resource |
| [pineconebyoc_amp_access.this](https://registry.terraform.io/providers/pinecone-io/pineconebyoc/latest/docs/resources/amp_access) | resource |
| [pineconebyoc_dns_delegation.this](https://registry.terraform.io/providers/pinecone-io/pineconebyoc/latest/docs/resources/dns_delegation) | resource |
| [pineconebyoc_dns_delegation_validation.this](https://registry.terraform.io/providers/pinecone-io/pineconebyoc/latest/docs/resources/dns_delegation_validation) | resource |
| [pineconebyoc_environment.this](https://registry.terraform.io/providers/pinecone-io/pineconebyoc/latest/docs/resources/environment) | resource |
| [pineconebyoc_environment_name.this](https://registry.terraform.io/providers/pinecone-io/pineconebyoc/latest/docs/resources/environment_name) | resource |
| [terraform_data.network_inputs](https://registry.terraform.io/providers/hashicorp/terraform/latest/docs/resources/data) | resource |
| [aws_caller_identity.runner](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| availability\_zones | Two or three availability zones in the region. Order matters when the module creates the network: each zone's position picks its subnet ranges. Set once: to change it, destroy the environment and install a new one. | `list(string)` | n/a | yes |
| region | AWS region of the environment. Configure the aws provider with the same region. | `string` | n/a | yes |
| aws\_controllers\_namespace | Namespace of the pinecone-byoc-aws-controllers Helm release. The IAM roles of the controllers trust their service accounts in this namespace. | `string` | `"kube-system"` | no |
| bootstrap\_namespace | Namespace of the pinecone-byoc-bootstrap Helm release. It holds Helm's release record, and the chart creates the namespaces the app expects. | `string` | `"pinecone-byoc"` | no |
| cidr\_block | IPv4 range, a /16 to a /20, of the VPC the module creates. With existing\_vpc, the range it carves its subnets from: no subnet of the VPC may use it, and the module associates it with the VPC unless one of the VPC's ranges covers it. Ignored with existing\_network. Set once: to change it, destroy the environment and install a new one. | `string` | `"10.0.0.0/16"` | no |
| cluster\_admin\_principal\_arns | IAM principals granted cluster admin through access entries, for example the identity that runs Helm. When set, it must include the identity that runs Terraform, which asks the cluster for the proof that registers the environment. Empty grants admin to the cluster's creator, at creation only, so if the registration fails, the same identity must apply again. Emptying the list after the cluster exists deletes every admin access entry and leaves nobody with cluster admin. | `list(string)` | `[]` | no |
| cluster\_endpoint\_public\_access\_cidrs | IPv4 ranges that may reach the Kubernetes API's public endpoint. It must include the addresses that Terraform and Helm run from, unless they run inside the VPC and the cluster's security group lets them in on port 443. Nodes and pods use the private endpoint. The default allows any address. | `list(string)` | <pre>[<br/>  "0.0.0.0/0"<br/>]</pre> | no |
| custom\_ami\_id | AMI for every base node pool, bootstrapped with nodeadm. Null for the EKS-optimized AL2023 image. | `string` | `null` | no |
| deletion\_protection | While true, a plan that destroys or replaces the environment's registration fails, which stops a full destroy and a replaced cluster before anything is deleted. Set to false and apply before a teardown, which then deletes the data buckets and their data. | `bool` | `true` | no |
| domain | Domain the environment is served under. Pinecone delegates pinecone.io, the default. For your own domain, set parent\_zone\_id to have the module write the delegation, or delegate it by hand between two applies (environment\_dns\_delegated). | `string` | `"pinecone.io"` | no |
| eks\_addon\_versions | Overrides for the EKS managed add-on builds, by add-on: kube\_proxy, vpc\_cni or ebs\_csi. An omitted one uses the build this release pins for kubernetes\_version. | `map(string)` | `{}` | no |
| endpoint\_allowed\_principals | AWS principals outside this account that may connect to the environment over PrivateLink, as account root, role or user ARNs. A connection is accepted without approval. This account is always allowed, and by default it is the only one. "*" allows every AWS account. | `list(string)` | `[]` | no |
| environment\_dns\_delegated | For a domain other than pinecone.io without parent\_zone\_id. false (stage 1) creates everything except the certificates, HTTPS listeners and PrivateLink endpoint service, which ACM and PrivateLink verify through public DNS, and bootstrap\_values is null. Delegate the fqdn output to the name\_servers output, then set true (stage 2) and apply again. Set it in your tfvars file, not with -var, or a later apply sets it back to false and removes the certificates and listeners. | `bool` | `false` | no |
| existing\_network | Use your existing subnets instead of creating a VPC: one private subnet per availability zone, and with public access, public subnets in two or more zones. The subnets must already route to the internet, and each private one must be at least a /24: every pod takes an address from it, so a /22 or larger leaves room to grow. Null creates the network. vpc\_id and private\_subnet\_ids are set once: to change them, destroy the environment and install a new one. | <pre>object({<br/>    vpc_id             = string<br/>    private_subnet_ids = list(string)<br/>    public_subnet_ids  = optional(list(string), [])<br/>  })</pre> | `null` | no |
| existing\_vpc | Create the environment's subnets in your existing VPC, from cidr\_block, instead of creating a VPC. Each private subnet uses the route table that your subnets in its zone use for egress, through a NAT, transit or virtual private gateway, a firewall endpoint, a network interface or an instance. Set route\_table\_ids by zone where a zone has more than one. A zone with none uses the main route table. With public access, public subnets route to the VPC's internet gateway through a route table of the module's. Null creates a VPC. Conflicts with existing\_network. vpc\_id is set once: to change it, destroy the environment and install a new one. | <pre>object({<br/>    vpc_id          = string<br/>    route_table_ids = optional(map(string), {})<br/>  })</pre> | `null` | no |
| gateway\_target\_groups | Health check and deregistration settings of gateway-proxy's target groups. A new pod takes traffic after one passing check, so a shorter interval shortens the gap while the gateway pod is replaced. | <pre>object({<br/>    health_check_interval_seconds = optional(number, 5)<br/>    healthy_threshold             = optional(number, 2)<br/>    deregistration_delay_seconds  = optional(number, 30)<br/>  })</pre> | `{}` | no |
| imds\_http\_tokens | IMDS token mode of the base node pools. required, the default, allows IMDSv2 only. optional allows IMDSv1 again, alongside IMDSv2. The node groups Pinecone creates set their own. | `string` | `"required"` | no |
| kms\_key\_arn | Customer KMS key for the data buckets (SSE-KMS), which the nodes are then allowed to use. Null for SSE-S3. | `string` | `null` | no |
| kubernetes\_version | Kubernetes version of the control plane. Defaults to the version this release ships. The add-ons follow it, at the builds this release pins. The base node pools keep their version. | `string` | `"1.35"` | no |
| name\_prefix | Prefix for resource names. Must stay stable for the life of the environment. | `string` | `"pc"` | no |
| node\_kubernetes\_version | Kubernetes version of the base node pools. Null keeps the version they run, which is the control plane's version when they were created. Rolling the base nodes to a new version is not supported. | `string` | `null` | no |
| node\_pools | Base node pools Terraform creates, where the platform and the operator run. One instance type per pool. desired\_size is set at creation only: the cluster autoscaler owns it afterwards. The database's own pools are the operator's, not these. | <pre>list(object({<br/>    name          = string<br/>    instance_type = optional(string, "m8g.xlarge")<br/>    min_size      = optional(number, 1)<br/>    max_size      = optional(number, 10)<br/>    desired_size  = optional(number, 3)<br/>    disk_size_gb  = optional(number, 100)<br/>    labels        = optional(map(string), {})<br/>    taints = optional(list(object({<br/>      key    = string<br/>      value  = string<br/>      effect = optional(string, "NO_SCHEDULE")<br/>    })), [])<br/>  }))</pre> | <pre>[<br/>  {<br/>    "name": "default"<br/>  }<br/>]</pre> | no |
| parent\_zone\_id | Route 53 zone in this account that holds your domain. The module writes the environment's NS delegation in it. Null for pinecone.io, and for a domain whose zone is elsewhere (environment\_dns\_delegated). | `string` | `null` | no |
| public\_access\_enabled | Serve the data plane on a public endpoint as well as PrivateLink. false makes the environment private-only: no public load balancer, and the chart binds only the private target groups. | `bool` | `true` | no |
| tags | Customer tags. They go on every resource, node instances and volumes included, and into the contract as customer\_tags. | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| aws\_controllers\_namespace | helm --namespace for the pinecone-byoc-aws-controllers release. |
| aws\_controllers\_values | Values for the pinecone-byoc-aws-controllers release: the cluster, VPC and IAM roles of the load balancer controller and cluster-autoscaler. Pass it with terraform output -json aws\_controllers\_values. |
| bootstrap\_namespace | helm --namespace for the pinecone-byoc-bootstrap release. |
| bootstrap\_values | Values for the pinecone-byoc-bootstrap release: names, ARNs and flags only. The app version is set at install, not here. Pass it with terraform output -json bootstrap\_values. Null in stage 1 of a domain you delegate by hand (environment\_dns\_delegated). |
| cluster\_name | EKS cluster name, for aws eks update-kubeconfig. |
| endpoint\_service\_name | PrivateLink service clients connect their interface endpoints to, with private DNS on. Null in stage 1 of a domain you delegate by hand. |
| environment\_name | Registered environment name. Index hosts live under it. |
| fqdn | Environment FQDN, <environment\_name>.<domain>. |
| name\_servers | Name servers of the environment's zone. Pinecone delegates fqdn to them on pinecone.io, the module does in parent\_zone\_id, and you do on a domain whose zone is elsewhere, before stage 2. |
| region | Region of the environment. |
<!-- END_TF_DOCS -->
