# Environment in your VPC

The environment runs in a VPC you already have. The module creates its own subnets there, from a range
you give it, and uses your route tables for egress. It creates no VPC, NAT gateway or internet gateway.

This root is the [public example](../public) with `cidr_block` and `existing_vpc` set in
`terraform.tfvars.example`:

```hcl
public_access_enabled = true
cidr_block            = "10.1.0.0/16"
existing_vpc = {
  vpc_id = "vpc-0123456789abcdef0"
}
```

For what the VPC needs, and how the module picks a route table in each zone, see
[Create subnets in your VPC](https://docs.pinecone.io/guides/production/bring-your-own-cloud/customize-terraform#create-subnets-in-your-vpc).
