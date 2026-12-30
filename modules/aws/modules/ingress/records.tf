resource "aws_route53_record" "service" {
  for_each = var.public_access_enabled ? toset(["*.svc", "metrics", "prometheus"]) : toset([])

  zone_id = var.zone_id
  name    = "${each.key}.${var.fqdn}"
  type    = "CNAME"
  ttl     = 300
  records = ["ingress.${var.fqdn}"]
}

# Only the public ALB gets a name: the private ALB admits only the NLB, so nothing reaches it by name.
resource "aws_route53_record" "ingress" {
  count = var.public_access_enabled ? 1 : 0

  zone_id = var.zone_id
  name    = "ingress.${var.fqdn}"
  type    = "A"

  alias {
    name                   = aws_lb.alb["public"].dns_name
    zone_id                = aws_lb.alb["public"].zone_id
    evaluate_target_health = true
  }
}
