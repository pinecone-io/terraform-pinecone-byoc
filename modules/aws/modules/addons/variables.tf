variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "environment_slug" {
  description = "The environment slug, <org>-byoc-<suffix>. Its last four characters suffix role names."
  type        = string
}

variable "cluster_name" {
  description = "Cluster name, read through the node groups so the EBS CSI add-on has nodes to become active on."
  type        = string
}

variable "oidc_provider_arn" {
  description = "IAM OIDC provider of the cluster."
  type        = string
}

variable "oidc_issuer" {
  description = "Issuer host and path, without https://."
  type        = string
}

variable "zone_id" {
  description = "The environment's zone, which external-dns and cert-manager write to."
  type        = string
}

variable "aws_controllers_namespace" {
  description = "Namespace of the controllers release, where the load balancer controller and cluster-autoscaler run."
  type        = string
}

variable "ebs_csi_addon_version" {
  description = "Pinned version of the EBS CSI managed add-on."
  type        = string
}

variable "operator_state_bucket_arn" {
  description = "The operator's Stack state bucket. The chart's stack cleanup may list and delete under .pulumi/ only."
  type        = string
}

variable "stack_cleanup_service_account" {
  description = "namespace:name of the chart's stack cleanup Job."
  type        = string
  default     = "pc-control-plane:pinecone-byoc-stack-cleanup"
}

variable "tags" {
  description = "Tags for every resource, and for the volumes the EBS CSI driver creates."
  type        = map(string)
}
