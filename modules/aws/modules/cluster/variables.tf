variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "environment_slug" {
  description = "The environment slug, <org>-byoc-<suffix>. The cluster is named cluster-<environment_slug>, and its last four characters suffix other names."
  type        = string
}

variable "kubernetes_version" {
  description = "Control plane Kubernetes version. The node groups don't follow it."
  type        = string
}

variable "node_kubernetes_version" {
  description = "Kubernetes version of the base node groups. Null keeps the version they run, which EKS sets to the control plane's at creation. Ignored with a custom AMI."
  type        = string
  default     = null
}

variable "eks_addon_versions" {
  description = "Pinned versions of the kube-proxy and VPC CNI managed add-ons."
  type = object({
    kube_proxy = string
    vpc_cni    = string
  })
}

variable "subnet_ids" {
  description = "Subnets for the control plane's network interfaces."
  type        = list(string)
}

variable "node_subnet_ids" {
  description = "Private subnets for the node groups, read through their egress routes."
  type        = list(string)
}

variable "node_pools" {
  description = "Managed node groups, one instance type each."
  type = list(object({
    name          = string
    instance_type = string
    min_size      = number
    max_size      = number
    desired_size  = number
    disk_size_gb  = number
    labels        = map(string)
    taints = list(object({
      key    = string
      value  = string
      effect = string
    }))
  }))
}

variable "custom_ami_id" {
  description = "AMI for every node group, bootstrapped with nodeadm. Null for the EKS-optimized AL2023 image."
  type        = string
}

variable "imds_http_tokens" {
  description = "IMDS token mode of the base node pools."
  type        = string
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "IPv4 ranges that reach the Kubernetes API's public endpoint."
  type        = list(string)
}

variable "cluster_admin_principal_arns" {
  description = "IAM principals granted cluster admin through access entries. Empty falls back to creator admin."
  type        = list(string)
}

variable "tags" {
  description = "Tags for every resource, node instances and volumes included."
  type        = map(string)
}
