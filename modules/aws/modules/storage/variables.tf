variable "name_prefix" {
  description = "Prefix for role and policy names. Bucket names don't take it: the app derives them from the slug."
  type        = string
}

variable "environment_slug" {
  description = "The environment slug, <org>-byoc-<suffix>. The app derives the bucket names from it."
  type        = string
}

variable "node_role_name" {
  description = "Node role that gets the assume-any-role policy the data importer uses."
  type        = string
}

variable "node_role_arn" {
  description = "Node role ARN. Its account is the one the storage-integration role trusts."
  type        = string
}

variable "deletion_protection" {
  description = "Keep the data buckets on destroy unless emptied: force_destroy is its negation."
  type        = bool
}

variable "kms_key_arn" {
  description = "Customer KMS key for the data buckets (SSE-KMS). Null for SSE-S3."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags for every resource."
  type        = map(string)
}
