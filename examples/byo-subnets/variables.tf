variable "account_id" {
  description = "The only AWS account this root may act on."
  type        = string
}

variable "region" {
  description = "AWS region of the environment."
  type        = string
}

variable "availability_zones" {
  description = "Two or three zones in the region."
  type        = list(string)
}

variable "public_access_enabled" {
  description = "Serve a public endpoint as well as PrivateLink. false makes the environment private-only."
  type        = bool
}

variable "endpoint_allowed_principals" {
  description = "AWS principals outside this account that may connect over PrivateLink."
  type        = list(string)
  default     = []
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "IPv4 ranges that may reach the Kubernetes API's public endpoint. They must include the addresses that Terraform and Helm run from. Null takes the module's default, any address."
  type        = list(string)
  default     = null
}

variable "cluster_admin_principal_arns" {
  description = "Principals that get cluster admin: the identity that runs Terraform, and the one that runs Helm."
  type        = list(string)
}

variable "tags" {
  description = "Customer tags for every resource."
  type        = map(string)
}

variable "deletion_protection" {
  description = "Refuse a plan that destroys or replaces the environment. Set to false and apply before a teardown, which then deletes the data buckets and their data."
  type        = bool
  default     = true
}

variable "domain" {
  description = "Domain the environment is served under. pinecone.io has Pinecone delegate it."
  type        = string
  default     = "pinecone.io"
}

variable "parent_zone_id" {
  description = "Route 53 zone in this account that holds a customer domain. Null for pinecone.io."
  type        = string
  default     = null
}

variable "environment_dns_delegated" {
  description = "Stage 2 of a domain whose zone is outside this account: true once you have delegated environment_fqdn. Set it here in terraform.tfvars, never with -var."
  type        = bool
  default     = false
}

variable "existing_network" {
  description = "Your VPC and subnets to adopt instead of creating a network. Null creates one."
  type = object({
    vpc_id             = string
    private_subnet_ids = list(string)
    public_subnet_ids  = optional(list(string), [])
  })
  default = null
}

variable "existing_vpc" {
  description = "Your VPC to create the subnets in instead of creating a VPC, and the route table per zone where detection can't choose. Null creates one."
  type = object({
    vpc_id          = string
    route_table_ids = optional(map(string), {})
  })
  default = null
}

variable "cidr_block" {
  description = "Range of the VPC the module creates, or of the subnets it creates in existing_vpc. Null takes the module's default, 10.0.0.0/16."
  type        = string
  default     = null
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version. Null takes the module's default, which ships with each BYOC release."
  type        = string
  default     = null
}

variable "node_kubernetes_version" {
  description = "Base pool version. Null keeps the base nodes on the version they run."
  type        = string
  default     = null
}

variable "eks_addon_versions" {
  description = "EKS add-on build overrides, by add-on: kube_proxy, vpc_cni or ebs_csi. Null, or an omitted one, takes the build the module pins for kubernetes_version."
  type        = map(string)
  default     = null
}

variable "name_prefix" {
  description = "Prefix for resource names. Must stay stable for the life of the environment."
  type        = string
  default     = "pc"
}
