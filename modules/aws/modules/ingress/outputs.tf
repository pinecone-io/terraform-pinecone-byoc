output "gateway_proxy_target_groups" {
  description = "Target group ARNs by load balancer and protocol (private-http1, private-http2, and the public pair with public access), for the chart's TargetGroupBindings."
  value       = { for k, tg in aws_lb_target_group.gateway_proxy : k => tg.arn }
}

output "certificate_arns" {
  description = "Validated certificate ARNs by key (public, private)."
  value       = { for k, v in aws_acm_certificate_validation.this : k => v.certificate_arn }
}

output "load_balancers" {
  description = "ARN and DNS name of each ALB, by key (public, private)."
  value       = { for k, lb in aws_lb.alb : k => { arn = lb.arn, dns_name = lb.dns_name } }
}

output "nlb" {
  description = "The PrivateLink NLB and its target group, which holds the private ALB."
  value = {
    arn              = aws_lb.privatelink.arn
    dns_name         = aws_lb.privatelink.dns_name
    target_group_arn = aws_lb_target_group.private_alb.arn
  }
}

output "endpoint_service_name" {
  description = "PrivateLink service name. Known only once the private DNS name is verified, so consumers can enable private DNS. Null until the FQDN is delegated."
  value       = local.verified_service_name
}

output "private_dns_name" {
  description = "Private DNS name consumers' endpoints resolve, *.private.<fqdn>. Null until the FQDN is delegated."
  value       = one(aws_vpc_endpoint_service.this[*].private_dns_name)
}

output "internal_endpoint_id" {
  description = "The endpoint in the environment's VPC that the platform's health checks use. Null until the FQDN is delegated."
  value       = one(aws_vpc_endpoint.internal[*].id)
}
