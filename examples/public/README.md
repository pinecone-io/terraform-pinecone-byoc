# Public environment

The default shape. The data plane is served on the internet and over PrivateLink, under a pinecone.io
name that Pinecone delegates, in a VPC the module creates.

## Files

| File | Contents |
| --- | --- |
| `main.tf` | The module call |
| `variables.tf` | The root's inputs |
| `terraform.tfvars.example` | Their values. Copy it to `terraform.tfvars` |
| `outputs.tf` | The Helm values and the names the install commands read |
| `terraform.tf` | Terraform and provider versions, and the encrypted S3 backend |
| `providers.tf` | The providers, pinned to your account |

In `terraform.tfvars.example`, fill in the first block. The optional block keeps the module's defaults
until you uncomment a line. In `terraform.tf`, point the backend at your own state bucket: versioned,
encrypted and private.

## Module source

`main.tf` calls `../../modules/aws`. In your own repository, pin a release from the registry:

```hcl
module "pinecone_byoc" {
  source  = "pinecone-io/byoc/pinecone//modules/aws"
  version = "0.1.0"
  # ...
}
```

Or from git:

```hcl
source = "git::https://github.com/pinecone-io/terraform-pinecone-byoc.git//modules/aws?ref=v0.1.0"
```

## Test

`tests/plan.tftest.hcl` plans this root with `terraform.tfvars.example` against mock providers. It calls
no AWS or Pinecone API.
