resource "aws_route53_record" "delegation" {
  count = var.parent_zone_id == null ? 0 : 1

  zone_id = var.parent_zone_id
  name    = var.fqdn
  type    = "NS"
  ttl     = 300
  records = aws_route53_zone.this.name_servers
}
