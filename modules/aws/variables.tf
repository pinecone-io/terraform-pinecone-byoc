variable "region" {
  description = "AWS region of the environment. Configure the aws provider with the same region."
  type        = string

  validation {
    condition     = can(regex("^[a-z]{2}(-gov)?-[a-z]+-[0-9]+$", var.region))
    error_message = "region must be an AWS region name, for example us-east-1."
  }
}

variable "availability_zones" {
  description = "Two or three availability zones in the region. Order matters when the module creates the network: each zone's position picks its subnet ranges. Set once: to change it, destroy the environment and install a new one."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) >= 2 && length(var.availability_zones) <= 3 && length(distinct(var.availability_zones)) == length(var.availability_zones)
    error_message = "availability_zones must list two or three distinct zones."
  }

  validation {
    condition     = alltrue([for zone in var.availability_zones : startswith(zone, var.region)])
    error_message = "Every availability zone must be in the region (${var.region})."
  }
}

variable "kubernetes_version" {
  description = "Kubernetes version of the control plane. Defaults to the version this release ships. The add-ons follow it, at the builds this release pins. The base node pools keep their version."
  type        = string
  default     = "1.35"
  nullable    = false

  validation {
    condition     = contains(keys(local.eks_addon_builds), var.kubernetes_version)
    error_message = "kubernetes_version ${var.kubernetes_version} isn't supported by this release. Supported: ${join(", ", sort(keys(local.eks_addon_builds)))}."
  }
}

variable "node_kubernetes_version" {
  description = "Kubernetes version of the base node pools. Null keeps the version they run, which is the control plane's version when they were created. Rolling the base nodes to a new version is not supported."
  type        = string
  default     = null

  validation {
    condition     = var.node_kubernetes_version == null || can(regex("^1\\.[0-9]{2}$", var.node_kubernetes_version))
    error_message = "node_kubernetes_version must be a minor version such as 1.35."
  }

  # Kubernetes' skew policy: a kubelet may trail the API server by three minors, never lead it.
  validation {
    condition     = var.node_kubernetes_version == null ? true : try(tonumber(split(".", var.node_kubernetes_version)[1]) <= tonumber(split(".", var.kubernetes_version)[1]) && tonumber(split(".", var.kubernetes_version)[1]) - tonumber(split(".", var.node_kubernetes_version)[1]) <= 3, false)
    error_message = "node_kubernetes_version (${coalesce(var.node_kubernetes_version, "null")}) must be at most kubernetes_version (${var.kubernetes_version}) and at most three minor versions behind it."
  }

  validation {
    condition     = var.node_kubernetes_version == null || var.custom_ami_id == null
    error_message = "With a custom AMI the AMI sets the node version. Roll the pools by changing custom_ami_id, and leave node_kubernetes_version null."
  }
}

variable "eks_addon_versions" {
  description = "Overrides for the EKS managed add-on builds, by add-on: kube_proxy, vpc_cni or ebs_csi. An omitted one uses the build this release pins for kubernetes_version."
  # A map, not an object: Terraform would silently drop a mistyped key from an object.
  type     = map(string)
  default  = {}
  nullable = false

  validation {
    condition     = length(setsubtract(keys(var.eks_addon_versions), ["kube_proxy", "vpc_cni", "ebs_csi"])) == 0
    error_message = "eks_addon_versions takes kube_proxy, vpc_cni and ebs_csi; ${join(", ", sort(setsubtract(keys(var.eks_addon_versions), ["kube_proxy", "vpc_cni", "ebs_csi"])))} isn't one of them."
  }

  validation {
    condition     = alltrue([for v in values(var.eks_addon_versions) : v == null || can(regex("^v[0-9]+\\.[0-9]+\\.[0-9]+-eksbuild\\.[0-9]+$", v))])
    error_message = "Add-on versions look like v1.35.3-eksbuild.1."
  }
}

variable "domain" {
  description = "Domain the environment is served under. Pinecone delegates pinecone.io, the default. For your own domain, set parent_zone_id to have the module write the delegation, or delegate it by hand between two applies (environment_dns_delegated)."
  type        = string
  default     = "pinecone.io"

  validation {
    condition     = can(regex("^([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+[a-z]{2,}$", var.domain))
    error_message = "domain must be a lowercase DNS name without a trailing dot."
  }

  # ACM caps a certificate's first name at 64 characters, and the private one is private.<environment>.<domain>.
  validation {
    condition     = var.domain == "pinecone.io" || length(var.domain) <= 64 - length("private.aws-${var.region}-ab12.byoc.")
    error_message = "${var.domain} is ${length(var.domain)} characters, and at most ${64 - length("private.aws-${var.region}-ab12.byoc.")} fit: the certificate that covers an environment in ${var.region} may not exceed 64 characters. Use a shorter domain."
  }
}

variable "parent_zone_id" {
  description = "Route 53 zone in this account that holds your domain. The module writes the environment's NS delegation in it. Null for pinecone.io, and for a domain whose zone is elsewhere (environment_dns_delegated)."
  type        = string
  default     = null

  validation {
    condition     = var.parent_zone_id == null || can(regex("^Z[0-9A-Z]+$", var.parent_zone_id))
    error_message = "parent_zone_id must be a Route 53 hosted zone ID (Z...)."
  }

  validation {
    condition     = var.parent_zone_id == null || var.domain != "pinecone.io"
    error_message = "parent_zone_id is for a customer's domain. Pinecone delegates pinecone.io environments itself."
  }
}

variable "environment_dns_delegated" {
  description = "For a domain other than pinecone.io without parent_zone_id. false (stage 1) creates everything except the certificates, HTTPS listeners and PrivateLink endpoint service, which ACM and PrivateLink verify through public DNS, and bootstrap_values is null. Delegate the fqdn output to the name_servers output, then set true (stage 2) and apply again. Set it in your tfvars file, not with -var, or a later apply sets it back to false and removes the certificates and listeners."
  type        = bool
  default     = false
  nullable    = false
}

variable "public_access_enabled" {
  description = "Serve the data plane on a public endpoint as well as PrivateLink. false makes the environment private-only: no public load balancer, and the chart binds only the private target groups."
  type        = bool
  default     = true
}

variable "endpoint_allowed_principals" {
  description = "AWS principals outside this account that may connect to the environment over PrivateLink, as account root, role or user ARNs. A connection is accepted without approval. This account is always allowed, and by default it is the only one. \"*\" allows every AWS account."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for p in var.endpoint_allowed_principals : p == "*" || can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(root$|(role|user)/.)", p))])
    error_message = "endpoint_allowed_principals takes \"*\", or IAM ARNs such as arn:aws:iam::111122223333:root."
  }
}

variable "deletion_protection" {
  description = "While true, a plan that destroys or replaces the environment's registration fails, which stops a full destroy and a replaced cluster before anything is deleted. Set to false and apply before a teardown, which then deletes the data buckets and their data."
  type        = bool
  default     = true
}

variable "name_prefix" {
  description = "Prefix for resource names. Must stay stable for the life of the environment."
  type        = string
  default     = "pc"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,11}$", var.name_prefix))
    error_message = "name_prefix must be 1-12 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "cidr_block" {
  description = "IPv4 range, a /16 to a /20, of the VPC the module creates. With existing_vpc, the range it carves its subnets from: no subnet of the VPC may use it, and the module associates it with the VPC unless one of the VPC's ranges covers it. Ignored with existing_network. Set once: to change it, destroy the environment and install a new one."
  type        = string
  default     = "10.0.0.0/16"
  nullable    = false

  validation {
    condition     = can(cidrhost(var.cidr_block, 0)) && contains(range(16, 21), try(tonumber(split("/", var.cidr_block)[1]), 0))
    error_message = "cidr_block must be a CIDR between a /16 and a /20: the subnet layout needs sixteen slots."
  }
}

variable "existing_network" {
  description = "Use your existing subnets instead of creating a VPC: one private subnet per availability zone, and with public access, public subnets in two or more zones. The subnets must already route to the internet, and each private one must be at least a /24: every pod takes an address from it, so a /22 or larger leaves room to grow. Null creates the network. vpc_id and private_subnet_ids are set once: to change them, destroy the environment and install a new one."
  type = object({
    vpc_id             = string
    private_subnet_ids = list(string)
    public_subnet_ids  = optional(list(string), [])
  })
  default = null

  validation {
    condition     = var.existing_network == null ? true : can(regex("^vpc-[0-9a-f]+$", var.existing_network.vpc_id))
    error_message = "existing_network.vpc_id must be a VPC ID (vpc-...)."
  }

  validation {
    condition = var.existing_network == null ? true : alltrue([
      for id in concat(var.existing_network.private_subnet_ids, var.existing_network.public_subnet_ids) : can(regex("^subnet-[0-9a-f]+$", id))
    ])
    error_message = "existing_network subnet IDs must be subnet IDs (subnet-...)."
  }

  validation {
    condition     = var.existing_network == null ? true : length(var.existing_network.private_subnet_ids) == length(var.availability_zones) && length(distinct(concat(var.existing_network.private_subnet_ids, var.existing_network.public_subnet_ids))) == length(concat(var.existing_network.private_subnet_ids, var.existing_network.public_subnet_ids))
    error_message = "existing_network needs exactly one private subnet per availability zone, and no subnet twice."
  }
}

variable "existing_vpc" {
  description = "Create the environment's subnets in your existing VPC, from cidr_block, instead of creating a VPC. Each private subnet uses the route table that your subnets in its zone use for egress, through a NAT, transit or virtual private gateway, a firewall endpoint, a network interface or an instance. Set route_table_ids by zone where a zone has more than one. A zone with none uses the main route table. With public access, public subnets route to the VPC's internet gateway through a route table of the module's. Null creates a VPC. Conflicts with existing_network. vpc_id is set once: to change it, destroy the environment and install a new one."
  type = object({
    vpc_id          = string
    route_table_ids = optional(map(string), {})
  })
  default = null

  validation {
    condition     = var.existing_vpc == null ? true : can(regex("^vpc-[0-9a-f]+$", var.existing_vpc.vpc_id))
    error_message = "existing_vpc.vpc_id must be a VPC ID (vpc-...)."
  }

  validation {
    condition     = var.existing_vpc == null ? true : alltrue([for id in values(var.existing_vpc.route_table_ids) : can(regex("^rtb-[0-9a-f]+$", id))])
    error_message = "existing_vpc.route_table_ids must map availability zones to route table IDs (rtb-...)."
  }

  validation {
    condition     = var.existing_vpc == null ? true : alltrue([for zone in keys(var.existing_vpc.route_table_ids) : contains(var.availability_zones, zone)])
    error_message = "existing_vpc.route_table_ids names ${var.existing_vpc == null ? "" : join(", ", [for zone in keys(var.existing_vpc.route_table_ids) : zone if !contains(var.availability_zones, zone)])}, not a zone in availability_zones (${join(", ", var.availability_zones)})."
  }

  validation {
    condition     = var.existing_vpc == null || var.existing_network == null
    error_message = "Set existing_vpc or existing_network, not both. existing_vpc creates the subnets in your VPC, and existing_network adopts subnets you already have."
  }
}

variable "node_pools" {
  description = "Base node pools Terraform creates, where the platform and the operator run. One instance type per pool. desired_size is set at creation only: the cluster autoscaler owns it afterwards. The database's own pools are the operator's, not these."
  type = list(object({
    name          = string
    instance_type = optional(string, "m8g.xlarge")
    min_size      = optional(number, 1)
    max_size      = optional(number, 10)
    desired_size  = optional(number, 3)
    disk_size_gb  = optional(number, 100)
    labels        = optional(map(string), {})
    taints = optional(list(object({
      key    = string
      value  = string
      effect = optional(string, "NO_SCHEDULE")
    })), [])
  }))
  default = [{ name = "default" }]

  validation {
    condition     = length(var.node_pools) > 0 && length(distinct([for p in var.node_pools : p.name])) == length(var.node_pools)
    error_message = "node_pools needs at least one pool, with unique names."
  }

  validation {
    condition     = alltrue([for p in var.node_pools : can(regex("^[a-z][a-z0-9-]{0,19}$", p.name)) && can(regex("^[a-z][a-z0-9-]*\\.[a-z0-9]+$", p.instance_type))])
    error_message = "Pool names are 1-20 lowercase letters, digits or hyphens, and instance_type is one EC2 type such as m8g.xlarge."
  }

  validation {
    condition     = alltrue([for p in var.node_pools : p.min_size <= p.desired_size && p.desired_size <= p.max_size && p.min_size >= 0])
    error_message = "Each pool needs 0 <= min_size <= desired_size <= max_size."
  }

  validation {
    condition     = alltrue(flatten([for p in var.node_pools : [for t in p.taints : contains(["NO_SCHEDULE", "NO_EXECUTE", "PREFER_NO_SCHEDULE"], t.effect)]]))
    error_message = "Taint effects are NO_SCHEDULE, NO_EXECUTE or PREFER_NO_SCHEDULE."
  }
}

variable "custom_ami_id" {
  description = "AMI for every base node pool, bootstrapped with nodeadm. Null for the EKS-optimized AL2023 image."
  type        = string
  default     = null

  validation {
    condition     = var.custom_ami_id == null || can(regex("^ami-[0-9a-f]+$", var.custom_ami_id))
    error_message = "custom_ami_id must be an AMI ID (ami-...)."
  }
}

variable "imds_http_tokens" {
  description = "IMDS token mode of the base node pools. required, the default, allows IMDSv2 only. optional allows IMDSv1 again, alongside IMDSv2. The node groups Pinecone creates set their own."
  type        = string
  default     = "required"

  validation {
    condition     = contains(["optional", "required"], var.imds_http_tokens)
    error_message = "imds_http_tokens must be optional or required."
  }
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "IPv4 ranges that may reach the Kubernetes API's public endpoint. It must include the addresses that Terraform and Helm run from, unless they run inside the VPC and the cluster's security group lets them in on port 443. Nodes and pods use the private endpoint. The default allows any address."
  type        = list(string)
  default     = ["0.0.0.0/0"]
  nullable    = false

  # EKS opens the endpoint to every address when it gets no ranges.
  validation {
    condition     = length(var.cluster_endpoint_public_access_cidrs) > 0
    error_message = "cluster_endpoint_public_access_cidrs needs at least one range."
  }

  validation {
    condition     = alltrue([for c in var.cluster_endpoint_public_access_cidrs : can(cidrnetmask(c))])
    error_message = "cluster_endpoint_public_access_cidrs takes IPv4 CIDRs such as 203.0.113.0/24."
  }
}

variable "cluster_admin_principal_arns" {
  description = "IAM principals granted cluster admin through access entries, for example the identity that runs Helm. When set, it must include the identity that runs Terraform, which asks the cluster for the proof that registers the environment. Empty grants admin to the cluster's creator, at creation only, so if the registration fails, the same identity must apply again. Emptying the list after the cluster exists deletes every admin access entry and leaves nobody with cluster admin."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for arn in var.cluster_admin_principal_arns : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(role|user)/", arn))])
    error_message = "cluster_admin_principal_arns must be IAM role or user ARNs."
  }
}

variable "kms_key_arn" {
  description = "Customer KMS key for the data buckets (SSE-KMS), which the nodes are then allowed to use. Null for SSE-S3."
  type        = string
  default     = null

  validation {
    # An alias ARN in the nodes' IAM policy doesn't authorize the key it points at.
    condition     = var.kms_key_arn == null || can(regex("^arn:aws[a-z-]*:kms:${var.region}:[0-9]{12}:key/(mrk-)?[0-9a-f-]+$", var.kms_key_arn))
    error_message = "kms_key_arn must be the ARN of a KMS key in ${var.region}, arn:aws:kms:${var.region}:<account>:key/<key id>. An alias ARN or a key in another region isn't accepted."
  }
}

variable "tags" {
  description = "Customer tags. They go on every resource, node instances and volumes included, and into the contract as customer_tags."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for k in keys(var.tags) : !startswith(k, "aws:") && !startswith(k, "pinecone:")])
    error_message = "Tag keys may not start with aws: or pinecone:, which are reserved."
  }
}

variable "bootstrap_namespace" {
  description = "Namespace of the pinecone-byoc-bootstrap Helm release. It holds Helm's release record, and the chart creates the namespaces the app expects."
  type        = string
  default     = "pinecone-byoc"

  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.bootstrap_namespace))
    error_message = "bootstrap_namespace must be a Kubernetes namespace name."
  }
}

variable "aws_controllers_namespace" {
  description = "Namespace of the pinecone-byoc-aws-controllers Helm release. The IAM roles of the controllers trust their service accounts in this namespace."
  type        = string
  default     = "kube-system"

  validation {
    condition     = can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", var.aws_controllers_namespace))
    error_message = "aws_controllers_namespace must be a Kubernetes namespace name."
  }
}

variable "gateway_target_groups" {
  description = "Health check and deregistration settings of gateway-proxy's target groups. A new pod takes traffic after one passing check, so a shorter interval shortens the gap while the gateway pod is replaced."
  type = object({
    health_check_interval_seconds = optional(number, 5)
    healthy_threshold             = optional(number, 2)
    deregistration_delay_seconds  = optional(number, 30)
  })
  default = {}

  validation {
    condition     = var.gateway_target_groups.health_check_interval_seconds >= 5 && var.gateway_target_groups.health_check_interval_seconds <= 300 && floor(var.gateway_target_groups.health_check_interval_seconds) == var.gateway_target_groups.health_check_interval_seconds
    error_message = "health_check_interval_seconds must be a whole number from 5 to 300, the ALB's range."
  }

  validation {
    condition     = var.gateway_target_groups.healthy_threshold >= 2 && var.gateway_target_groups.healthy_threshold <= 10 && floor(var.gateway_target_groups.healthy_threshold) == var.gateway_target_groups.healthy_threshold
    error_message = "healthy_threshold must be a whole number from 2 to 10, the ALB's range."
  }

  validation {
    condition     = var.gateway_target_groups.deregistration_delay_seconds >= 0 && var.gateway_target_groups.deregistration_delay_seconds <= 3600 && floor(var.gateway_target_groups.deregistration_delay_seconds) == var.gateway_target_groups.deregistration_delay_seconds
    error_message = "deregistration_delay_seconds must be a whole number from 0 to 3600, the ALB's range."
  }
}
