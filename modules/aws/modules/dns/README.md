# DNS submodule

The environment's Route 53 zone, `<environment_name>.<domain>`. With `parent_zone_id`, it also writes the NS delegation into the parent zone. On pinecone.io the `pineconebyoc` provider delegates instead, and on a domain whose zone is elsewhere the customer delegates by hand. The zone is force-deleted on destroy, because the app writes records Terraform doesn't track.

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
| [aws_route53_record.delegation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_zone.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_zone) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| fqdn | The environment's FQDN, <environment\_name>.<domain>. The module creates its zone. | `string` | n/a | yes |
| tags | Tags for every resource. | `map(string)` | n/a | yes |
| parent\_zone\_id | Same-account Route 53 zone of the parent domain. When set, the module writes the NS delegation. Null for pinecone.io, which Pinecone delegates, and for a parent zone elsewhere, which the customer delegates. | `string` | `null` | no |

## Outputs

| Name | Description |
|------|-------------|
| delegated\_fqdn | The FQDN, read through the NS record when this module writes it, so names that verify through public DNS wait for the delegation. |
| fqdn | The environment's FQDN. |
| name\_servers | The environment zone's name servers, for whoever delegates the FQDN to it. |
| zone\_id | The environment's zone ID. |
<!-- END_TF_DOCS -->
