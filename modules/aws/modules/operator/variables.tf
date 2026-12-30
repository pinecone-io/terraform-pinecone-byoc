variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "environment_slug" {
  description = "The environment slug, <org>-byoc-<suffix>. It names the state bucket, and its last four characters suffix other names."
  type        = string
}

variable "region" {
  description = "Region of the state bucket and key, for the Stack backend URLs."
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

variable "operator_namespace" {
  description = "Every service account in it may assume the operator role: the operator and its Stack workloads."
  type        = string
  default     = "pulumi-kubernetes-operator"
}

variable "node_role_name" {
  description = "Node role that may use the operator's KMS key."
  type        = string
}

variable "node_role_arn" {
  description = "ARN of the node role, the only role the operator may give its nodes."
  type        = string
}

variable "tags" {
  description = "Tags for every resource."
  type        = map(string)
}
