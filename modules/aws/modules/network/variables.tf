variable "name_prefix" {
  description = "Prefix for resource names."
  type        = string
}

variable "environment_slug" {
  description = "The environment slug, <org>-byoc-<suffix>. Its last four characters suffix resource names."
  type        = string
}

variable "availability_zones" {
  description = "Zones the environment is built in. Each zone's position picks its subnet ranges."
  type        = list(string)
}

variable "cidr_block" {
  description = "IPv4 range, a /16 to a /20, of the VPC the module creates, or the range it carves its subnets from in existing_vpc."
  type        = string
}

variable "existing_network" {
  description = "Subnets to adopt instead of creating a VPC: one private subnet per zone, and public ones when public access is on."
  type = object({
    vpc_id             = string
    private_subnet_ids = list(string)
    public_subnet_ids  = optional(list(string), [])
  })
  default = null
}

variable "existing_vpc" {
  description = "The customer's VPC to create the subnets in instead of creating a VPC. Private subnets use the route table that egresses for the customer's own subnets in each zone, or route_table_ids by zone. Public subnets, with public access only, route to the VPC's internet gateway."
  type = object({
    vpc_id          = string
    route_table_ids = optional(map(string), {})
  })
  default = null
}

variable "public_access_enabled" {
  description = "Whether the environment serves a public endpoint. Adopted public subnets are checked, and public subnets in the customer's VPC created, only then."
  type        = bool
}

variable "tags" {
  description = "Tags for every resource."
  type        = map(string)
}
