resource "aws_lb" "privatelink" {
  name                             = "${var.name_prefix}-nlb-${local.slug_suffix}"
  internal                         = true
  load_balancer_type               = "network"
  subnets                          = var.private_subnet_ids
  security_groups                  = [aws_security_group.nlb.id]
  enable_cross_zone_load_balancing = true

  tags = merge(var.tags, { Name = "${var.name_prefix}-nlb" })
}

resource "aws_lb_target_group" "private_alb" {
  name = substr("${var.environment_slug}-tg", 0, 32)
  # From the listener, not a literal: the attachment then waits for the listener, and destroy
  # deletes this group before the listener, which frees the listener at once. 443 until the listener exists.
  port        = try(aws_lb_listener.alb_https["private"].port, 443)
  protocol    = "TCP"
  target_type = "alb"
  vpc_id      = var.vpc_id

  health_check {
    enabled  = true
    protocol = "HTTPS"
    port     = "traffic-port"
  }

  tags = merge(var.tags, { Name = "${var.environment_slug}-alb-tg" })
}

resource "aws_lb_listener" "privatelink" {
  load_balancer_arn = aws_lb.privatelink.arn
  port              = 443
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.private_alb.arn
  }

  tags = var.tags
}

resource "aws_lb_target_group_attachment" "private_alb" {
  count = var.dns_delegated ? 1 : 0

  target_group_arn = aws_lb_target_group.private_alb.arn
  target_id        = aws_lb.alb["private"].arn
  port             = aws_lb_listener.alb_https["private"].port
}

data "aws_caller_identity" "this" {}

data "aws_partition" "this" {}

locals {
  # The in-VPC endpoint below connects from this account, so a narrowed list must not shut it out.
  this_account                = "arn:${data.aws_partition.this.partition}:iam::${data.aws_caller_identity.this.account_id}:root"
  endpoint_allowed_principals = contains(var.endpoint_allowed_principals, "*") ? ["*"] : distinct(concat([local.this_account], var.endpoint_allowed_principals))
}

# Created with its private DNS name, never updated to add one: the verification record reads a configuration
# that only a create leaves unknown at plan.
resource "aws_vpc_endpoint_service" "this" {
  count = var.dns_delegated ? 1 : 0

  acceptance_required        = false
  allowed_principals         = local.endpoint_allowed_principals
  network_load_balancer_arns = [aws_lb.privatelink.arn]
  private_dns_name           = "*.private.${var.fqdn}"

  tags = merge(var.tags, { Name = "${var.name_prefix}-vpces-${local.slug_suffix}" })

  depends_on = [var.delegated_fqdn]
}

resource "aws_route53_record" "private_dns_verification" {
  count = var.dns_delegated ? 1 : 0

  zone_id = var.zone_id
  name    = "${aws_vpc_endpoint_service.this[0].private_dns_name_configuration[0].name}.${var.fqdn}"
  type    = "TXT"
  ttl     = 1800
  records = [aws_vpc_endpoint_service.this[0].private_dns_name_configuration[0].value]
}

# The one provider-native wait in the modules: AWS verifies the name by reading the TXT record, which must exist first.
resource "aws_vpc_endpoint_service_private_dns_verification" "this" {
  count = var.dns_delegated ? 1 : 0

  service_id            = aws_route53_record.private_dns_verification[0].fqdn != null ? aws_vpc_endpoint_service.this[0].id : null
  wait_for_verification = true
}

locals {
  # Known only once the name is verified, so an endpoint with private DNS can be created against it.
  verified_service_name = one(aws_vpc_endpoint_service_private_dns_verification.this[*].service_id) != null ? aws_vpc_endpoint_service.this[0].service_name : null
}

# The in-VPC endpoint: the platform's health checks reach *.svc.private through it.
resource "aws_vpc_endpoint" "internal" {
  count = var.dns_delegated ? 1 : 0

  vpc_id              = var.vpc_id
  service_name        = local.verified_service_name
  vpc_endpoint_type   = "Interface"
  subnet_ids          = var.private_subnet_ids
  security_group_ids  = [var.node_security_group_id]
  private_dns_enabled = true

  tags = merge(var.tags, { Name = "${var.name_prefix}-vpce-internal-${local.slug_suffix}" })

  timeouts {
    create = "15m"
  }
}
