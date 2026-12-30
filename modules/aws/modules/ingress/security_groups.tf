resource "aws_security_group" "lb_backend" {
  name        = "${var.name_prefix}-lb-backend-${local.slug_suffix}"
  description = "Shared backend security group for load balancers"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name_prefix}-lb-backend-sg" })
}

resource "aws_vpc_security_group_egress_rule" "lb_backend_all" {
  security_group_id = aws_security_group.lb_backend.id
  description       = "All outbound traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.tags
}

# TargetGroupBindings register pod IPs, so the backend group must reach the pods directly.
resource "aws_vpc_security_group_ingress_rule" "lb_backend_to_pods" {
  security_group_id            = var.node_security_group_id
  description                  = "Load balancers to gateway-proxy pods"
  ip_protocol                  = "tcp"
  from_port                    = var.gateway_proxy_port
  to_port                      = var.gateway_proxy_port
  referenced_security_group_id = aws_security_group.lb_backend.id

  tags = var.tags
}

resource "aws_security_group" "nlb" {
  name        = "${var.name_prefix}-nlb-${local.slug_suffix}"
  description = "Security group for ${var.name_prefix} NLB"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name_prefix}-nlb-sg" })
}

resource "aws_vpc_security_group_ingress_rule" "nlb_https" {
  security_group_id = aws_security_group.nlb.id
  description       = "HTTPS from anywhere"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.tags
}

resource "aws_vpc_security_group_egress_rule" "nlb_https" {
  security_group_id = aws_security_group.nlb.id
  description       = "HTTPS to ALB"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.tags
}

resource "aws_security_group" "private_alb" {
  name        = "${var.name_prefix}-private-alb-${local.slug_suffix}"
  description = "Security group for ${var.name_prefix} private ALB - only from NLB"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name_prefix}-private-alb-sg" })
}

resource "aws_vpc_security_group_ingress_rule" "private_alb_from_nlb" {
  security_group_id            = aws_security_group.private_alb.id
  description                  = "HTTPS from NLB only"
  ip_protocol                  = "tcp"
  from_port                    = 443
  to_port                      = 443
  referenced_security_group_id = aws_security_group.nlb.id

  tags = var.tags
}

resource "aws_vpc_security_group_egress_rule" "private_alb_all" {
  security_group_id = aws_security_group.private_alb.id
  description       = "All outbound traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.tags
}

resource "aws_security_group" "public_alb" {
  count = var.public_access_enabled ? 1 : 0

  name        = "${var.name_prefix}-public-alb-${local.slug_suffix}"
  description = "Security group for ${var.name_prefix} public ALB - HTTPS from anywhere"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, { Name = "${var.name_prefix}-public-alb-sg" })
}

resource "aws_vpc_security_group_ingress_rule" "public_alb_https" {
  count = var.public_access_enabled ? 1 : 0

  security_group_id = aws_security_group.public_alb[0].id
  description       = "HTTPS from anywhere"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.tags
}

resource "aws_vpc_security_group_egress_rule" "public_alb_all" {
  count = var.public_access_enabled ? 1 : 0

  security_group_id = aws_security_group.public_alb[0].id
  description       = "All outbound traffic"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"

  tags = var.tags
}
