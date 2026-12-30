# Ingress submodule

Every load balancer: a private ALB, a public ALB when public access is on, their gateway-proxy target groups and listener rules, the ACM certificates and their validation records, the PrivateLink NLB and endpoint service, and the in-VPC endpoint the platform's health checks use. The chart's TargetGroupBindings register the gateway-proxy pods in these target groups.

With `dns_delegated = false`, it creates the load balancers, target groups and CAA records only. The certificates, HTTPS listeners, listener rules, NLB attachment, PrivateLink endpoint service and in-VPC endpoint wait for `dns_delegated = true`, because ACM and PrivateLink verify names through public DNS.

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
| [aws_acm_certificate.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate) | resource |
| [aws_acm_certificate_validation.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/acm_certificate_validation) | resource |
| [aws_lb.alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb) | resource |
| [aws_lb.privatelink](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb) | resource |
| [aws_lb_listener.alb_https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener) | resource |
| [aws_lb_listener.privatelink](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener) | resource |
| [aws_lb_listener_rule.gateway_proxy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_listener_rule) | resource |
| [aws_lb_target_group.gateway_proxy](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group) | resource |
| [aws_lb_target_group.private_alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group) | resource |
| [aws_lb_target_group_attachment.private_alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/lb_target_group_attachment) | resource |
| [aws_route53_record.caa](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_record.ingress](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_record.private_dns_verification](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_record.service](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_route53_record.validation](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/route53_record) | resource |
| [aws_security_group.lb_backend](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_security_group.nlb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_security_group.private_alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_security_group.public_alb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/security_group) | resource |
| [aws_vpc_endpoint.internal](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_endpoint) | resource |
| [aws_vpc_endpoint_service.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_endpoint_service) | resource |
| [aws_vpc_endpoint_service_private_dns_verification.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_endpoint_service_private_dns_verification) | resource |
| [aws_vpc_security_group_egress_rule.lb_backend_all](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_egress_rule.nlb_https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_egress_rule.private_alb_all](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_egress_rule.public_alb_all](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_egress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.lb_backend_to_pods](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.nlb_https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.private_alb_from_nlb](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_vpc_security_group_ingress_rule.public_alb_https](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/vpc_security_group_ingress_rule) | resource |
| [aws_caller_identity.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_partition.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| delegated\_fqdn | The environment's FQDN, read through whatever delegates it. Only for the order: names that ACM and PrivateLink verify through public DNS wait for it. | `string` | n/a | yes |
| dns\_delegated | Whether the environment's FQDN is delegated, so ACM and PrivateLink can verify names in it through public DNS. false creates no certificates, HTTPS listeners, listener rules, NLB attachment, PrivateLink endpoint service or in-VPC endpoint. The load balancers and target groups exist either way. | `bool` | n/a | yes |
| domain | Parent domain the environment is served under. The ALBs route *.<domain>. | `string` | n/a | yes |
| endpoint\_allowed\_principals | Principals allowed to connect endpoints to the PrivateLink service, next to this account. | `list(string)` | n/a | yes |
| environment\_name | Environment name, for example aws-us-east-1-ab12.byoc. The ALB names take its first label. | `string` | n/a | yes |
| environment\_slug | The environment slug, <org>-byoc-<suffix>. It names the NLB target group, and its last four characters suffix other names. | `string` | n/a | yes |
| fqdn | The environment's FQDN, <environment\_name>.<domain>. | `string` | n/a | yes |
| gateway\_target\_groups | Health check interval, healthy threshold and deregistration delay of gateway-proxy's target groups. | <pre>object({<br/>    health_check_interval_seconds = number<br/>    healthy_threshold             = number<br/>    deregistration_delay_seconds  = number<br/>  })</pre> | n/a | yes |
| name\_prefix | Prefix for resource names. | `string` | n/a | yes |
| node\_security\_group\_id | Security group of the nodes running gateway-proxy. The load balancers' backend group is let in on gateway\_proxy\_port. | `string` | n/a | yes |
| pinecone\_hosted | Whether the domain is Pinecone's, which lets the private certificate lead with its wildcard. | `bool` | n/a | yes |
| private\_subnet\_ids | Subnets for the private ALB, the NLB and the endpoint the platform's health checks use, one per zone. | `list(string)` | n/a | yes |
| public\_access\_enabled | Create the internet-facing ALB and its DNS name. | `bool` | n/a | yes |
| public\_subnet\_ids | Subnets for the internet-facing ALB, one per zone. | `list(string)` | n/a | yes |
| tags | Tags for every resource. | `map(string)` | n/a | yes |
| vpc\_id | VPC of the load balancers and target groups. | `string` | n/a | yes |
| zone\_id | The environment's zone for certificate validation, service records and the PrivateLink verification record. | `string` | n/a | yes |
| gateway\_proxy\_port | Container port of the gateway-proxy pods. TargetGroupBindings register pod IPs on it. | `number` | `8443` | no |

## Outputs

| Name | Description |
|------|-------------|
| certificate\_arns | Validated certificate ARNs by key (public, private). |
| endpoint\_service\_name | PrivateLink service name. Known only once the private DNS name is verified, so consumers can enable private DNS. Null until the FQDN is delegated. |
| gateway\_proxy\_target\_groups | Target group ARNs by load balancer and protocol (private-http1, private-http2, and the public pair with public access), for the chart's TargetGroupBindings. |
| internal\_endpoint\_id | The endpoint in the environment's VPC that the platform's health checks use. Null until the FQDN is delegated. |
| load\_balancers | ARN and DNS name of each ALB, by key (public, private). |
| nlb | The PrivateLink NLB and its target group, which holds the private ALB. |
| private\_dns\_name | Private DNS name consumers' endpoints resolve, *.private.<fqdn>. Null until the FQDN is delegated. |
<!-- END_TF_DOCS -->
