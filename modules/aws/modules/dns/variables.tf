variable "fqdn" {
  description = "The environment's FQDN, <environment_name>.<domain>. The module creates its zone."
  type        = string
}

variable "parent_zone_id" {
  description = "Same-account Route 53 zone of the parent domain. When set, the module writes the NS delegation. Null for pinecone.io, which Pinecone delegates, and for a parent zone elsewhere, which the customer delegates."
  type        = string
  default     = null
}

variable "tags" {
  description = "Tags for every resource."
  type        = map(string)
}
