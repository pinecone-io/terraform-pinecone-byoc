output "zone_id" {
  description = "The environment's zone ID."
  value       = aws_route53_zone.this.zone_id
}

output "name_servers" {
  description = "The environment zone's name servers, for whoever delegates the FQDN to it."
  value       = aws_route53_zone.this.name_servers
}

output "fqdn" {
  description = "The environment's FQDN."
  value       = aws_route53_zone.this.name
}

output "delegated_fqdn" {
  description = "The FQDN, read through the NS record when this module writes it, so names that verify through public DNS wait for the delegation."
  value       = coalesce(one(aws_route53_record.delegation[*].name), aws_route53_zone.this.name)
}
