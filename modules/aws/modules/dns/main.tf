# The app writes records Terraform doesn't track (external-dns, cert-manager), so destroy must delete them.
resource "aws_route53_zone" "this" {
  name          = var.fqdn
  comment       = "Pinecone BYOC environment ${var.fqdn}"
  force_destroy = true

  tags = var.tags
}
