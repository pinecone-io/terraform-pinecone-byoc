variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "environment_slug" {
  description = "The environment slug, <org>-byoc-<suffix>. It names the NLB target group, and its last four characters suffix other names."
  type        = string
}

variable "environment_name" {
  description = "Environment name, for example aws-us-east-1-ab12.byoc. The ALB names take its first label."
  type        = string
}

variable "domain" {
  description = "Parent domain the environment is served under. The ALBs route *.<domain>."
  type        = string
}

variable "pinecone_hosted" {
  description = "Whether the domain is Pinecone's, which lets the private certificate lead with its wildcard."
  type        = bool
}

variable "zone_id" {
  description = "The environment's zone for certificate validation, service records and the PrivateLink verification record."
  type        = string
}

variable "fqdn" {
  description = "The environment's FQDN, <environment_name>.<domain>."
  type        = string
}

variable "delegated_fqdn" {
  description = "The environment's FQDN, read through whatever delegates it. Only for the order: names that ACM and PrivateLink verify through public DNS wait for it."
  type        = string
}

variable "dns_delegated" {
  description = "Whether the environment's FQDN is delegated, so ACM and PrivateLink can verify names in it through public DNS. false creates no certificates, HTTPS listeners, listener rules, NLB attachment, PrivateLink endpoint service or in-VPC endpoint. The load balancers and target groups exist either way."
  type        = bool
}

variable "vpc_id" {
  description = "VPC of the load balancers and target groups."
  type        = string
}

variable "public_subnet_ids" {
  description = "Subnets for the internet-facing ALB, one per zone."
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "Subnets for the private ALB, the NLB and the endpoint the platform's health checks use, one per zone."
  type        = list(string)
}

variable "node_security_group_id" {
  description = "Security group of the nodes running gateway-proxy. The load balancers' backend group is let in on gateway_proxy_port."
  type        = string
}

variable "gateway_proxy_port" {
  description = "Container port of the gateway-proxy pods. TargetGroupBindings register pod IPs on it."
  type        = number
  default     = 8443
}

variable "gateway_target_groups" {
  description = "Health check interval, healthy threshold and deregistration delay of gateway-proxy's target groups."
  type = object({
    health_check_interval_seconds = number
    healthy_threshold             = number
    deregistration_delay_seconds  = number
  })
}

variable "public_access_enabled" {
  description = "Create the internet-facing ALB and its DNS name."
  type        = bool
}

variable "endpoint_allowed_principals" {
  description = "Principals allowed to connect endpoints to the PrivateLink service, next to this account."
  type        = list(string)
}

variable "tags" {
  description = "Tags for every resource."
  type        = map(string)
}
