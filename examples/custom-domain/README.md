# Environment under your own domain

The environment is served under your domain instead of a pinecone.io name.

This root is the [public example](../public) with two values set in `terraform.tfvars.example`:

```hcl
domain         = "byoc.example.com"
parent_zone_id = "Z0123456789EXAMPLE"
```

A domain whose zone is outside the account leaves out `parent_zone_id` and installs in two applies. See
[Use your own domain](https://docs.pinecone.io/guides/production/bring-your-own-cloud/customize-terraform#use-your-own-domain).
