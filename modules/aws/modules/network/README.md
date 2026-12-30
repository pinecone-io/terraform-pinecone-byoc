# Network submodule

The VPC the environment runs in: public and private subnets in each zone, one NAT gateway per zone, route tables and an S3 gateway endpoint.

With `existing_vpc`, it creates the subnets in the customer's VPC instead. It associates `cidr_block` with the VPC unless a VPC range covers it, refuses a range the customer's subnets use, puts each private subnet on the customer's route table for egress in its zone, and gives public subnets a route table of its own to the customer's internet gateway. It creates no NAT gateway, internet gateway or endpoint.

With `existing_network`, it creates nothing and uses the customer's subnets, after checking that they are in the given VPC and zones.

Every data source reads a customer input, or IDs another such read returned, so plans stay clean.

Internal to [`modules/aws`](../../README.md). Not a supported interface on its own.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.11, < 2.0 |
| aws | >= 6.0, < 7.0 |

## Providers

| Name | Version |
|------|---------|
| aws | >= 6.0, < 7.0 |

## Modules

No modules.

## Resources

| Name | Type |
|------|------|
| [aws_eip.nat](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/eip) | resource |
| [aws_internet_gateway.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/internet_gateway) | resource |
| [aws_nat_gateway.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/nat_gateway) | resource |
| [aws_route.private_nat](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route) | resource |
| [aws_route.public_internet](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route) | resource |
| [aws_route_table.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) | resource |
| [aws_route_table.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table) | resource |
| [aws_route_table_association.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association) | resource |
| [aws_route_table_association.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route_table_association) | resource |
| [aws_subnet.private](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet) | resource |
| [aws_subnet.public](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/subnet) | resource |
| [aws_vpc.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc) | resource |
| [aws_vpc_endpoint.s3](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_endpoint) | resource |
| [aws_vpc_ipv4_cidr_block_association.existing](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_ipv4_cidr_block_association) | resource |
| [aws_internet_gateway.existing](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/internet_gateway) | data source |
| [aws_route_table.existing](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/route_table) | data source |
| [aws_route_tables.existing](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/route_tables) | data source |
| [aws_subnet.adopted](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnet) | data source |
| [aws_subnet.existing](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnet) | data source |
| [aws_subnets.existing](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/subnets) | data source |
| [aws_vpc.existing](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/vpc) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| availability\_zones | Zones the environment is built in. Each zone's position picks its subnet ranges. | `list(string)` | n/a | yes |
| cidr\_block | IPv4 range, a /16 to a /20, of the VPC the module creates, or the range it carves its subnets from in existing\_vpc. | `string` | n/a | yes |
| environment\_slug | The environment slug, <org>-byoc-<suffix>. Its last four characters suffix resource names. | `string` | n/a | yes |
| name\_prefix | Prefix for resource names. | `string` | n/a | yes |
| public\_access\_enabled | Whether the environment serves a public endpoint. Adopted public subnets are checked, and public subnets in the customer's VPC created, only then. | `bool` | n/a | yes |
| tags | Tags for every resource. | `map(string)` | n/a | yes |
| existing\_network | Subnets to adopt instead of creating a VPC: one private subnet per zone, and public ones when public access is on. | <pre>object({<br/>    vpc_id             = string<br/>    private_subnet_ids = list(string)<br/>    public_subnet_ids  = optional(list(string), [])<br/>  })</pre> | `null` | no |
| existing\_vpc | The customer's VPC to create the subnets in instead of creating a VPC. Private subnets use the route table that egresses for the customer's own subnets in each zone, or route\_table\_ids by zone. Public subnets, with public access only, route to the VPC's internet gateway. | <pre>object({<br/>    vpc_id          = string<br/>    route_table_ids = optional(map(string), {})<br/>  })</pre> | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| nat\_public\_ips | Egress addresses of the NAT gateways the module created, for allowlists. Empty in the customer's VPC or on adopted subnets. |
| node\_subnet\_ids | Private subnets read through their route table associations where the module makes one, so node groups placed on them join with egress. |
| private\_route\_table\_ids | Route table each created private subnet is associated with, by zone. A zone left out uses the VPC's main route table. Empty when subnets are adopted. |
| private\_subnet\_ids | Private subnets, in availability\_zones order when created. |
| public\_subnet\_ids | Public subnets, in availability\_zones order when created. None in the customer's VPC without public access. |
| vpc\_id | VPC the environment runs in. |
| zone\_ordered\_private\_subnet\_ids | Private subnets, in availability\_zones order, adopted ones too. |
<!-- END_TF_DOCS -->
