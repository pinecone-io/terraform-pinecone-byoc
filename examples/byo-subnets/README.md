# Environment on your own subnets

The environment runs on subnets you already have. The module creates no VPC, subnets, NAT gateways or
routes.

This root is the [public example](../public) with `existing_network` set in `terraform.tfvars.example`:

```hcl
public_access_enabled = true
existing_network = {
  vpc_id             = "vpc-0123456789abcdef0"
  private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
  public_subnet_ids  = ["subnet-0bbbbbbbbbbbbbbb1", "subnet-0bbbbbbbbbbbbbbb2"]
}
```

For what the subnets need, see
[Use your existing subnets](https://docs.pinecone.io/guides/production/bring-your-own-cloud/customize-terraform#use-your-existing-subnets).
