locals {
  # The ALB names existing BYOC environments use.
  load_balancers = merge(
    {
      private = {
        name            = trim(substr("${local.env_label}-priv-alb", 0, 32), "-")
        internal        = true
        subnets         = var.private_subnet_ids
        security_groups = [aws_security_group.private_alb.id, aws_security_group.lb_backend.id]
      }
    },
    var.public_access_enabled ? {
      public = {
        name            = trim(substr("${local.env_label}-alb", 0, 32), "-")
        internal        = false
        subnets         = var.public_subnet_ids
        security_groups = [aws_security_group.public_alb[0].id, aws_security_group.lb_backend.id]
      }
    } : {},
  )

  target_groups = merge([
    for lb in keys(local.load_balancers) : {
      for version in ["HTTP2", "HTTP1"] : "${lb}-${lower(version)}" => {
        lb      = lb
        version = version
        name    = "${var.name_prefix}-${local.slug_suffix}-${lb == "private" ? "priv" : "pub"}-${lower(version)}"
      }
    }
  ]...)

  # gRPC first, then HTTP/1: the HTTP/1 rule matches every request to the host.
  # The no-host "/" rule is on the private ALB only: the NLB health check reaches it without a Host header.
  listener_rules = merge([
    for lb in keys(local.load_balancers) : merge(
      { "${lb}-grpc" = { lb = lb, priority = 1, tg = "${lb}-http2", host = true, grpc = true, exact_root = false } },
      lb == "private" ? { "${lb}-root" = { lb = lb, priority = 2, tg = "${lb}-http1", host = false, grpc = false, exact_root = true } } : {},
      { "${lb}-http1" = { lb = lb, priority = 3, tg = "${lb}-http1", host = true, grpc = false, exact_root = false } },
    )
  ]...)
}

resource "aws_lb" "alb" {
  for_each = local.load_balancers

  name               = each.value.name
  internal           = each.value.internal
  load_balancer_type = "application"
  subnets            = each.value.subnets
  security_groups    = each.value.security_groups

  tags = merge(var.tags, { Name = each.value.name })
}

# The chart's TargetGroupBindings register gateway-proxy pod IPs here. Terraform never reads them back.
resource "aws_lb_target_group" "gateway_proxy" {
  for_each = local.target_groups

  name                 = each.value.name
  port                 = 443
  protocol             = "HTTPS"
  protocol_version     = each.value.version
  target_type          = "ip"
  vpc_id               = var.vpc_id
  deregistration_delay = var.gateway_target_groups.deregistration_delay_seconds

  # A new pod takes traffic after one passing check, so the interval bounds the gap when a gateway pod moves.
  health_check {
    enabled             = true
    protocol            = "HTTPS"
    path                = "/"
    port                = "traffic-port"
    matcher             = "200"
    interval            = var.gateway_target_groups.health_check_interval_seconds
    timeout             = min(5, var.gateway_target_groups.health_check_interval_seconds - 1)
    healthy_threshold   = var.gateway_target_groups.healthy_threshold
    unhealthy_threshold = 2
  }

  tags = merge(var.tags, { Name = each.value.name })

  lifecycle {
    precondition {
      condition     = length(each.value.name) <= 32
      error_message = "Target group names are limited to 32 characters. Shorten name_prefix."
    }
  }
}

resource "aws_lb_listener" "alb_https" {
  for_each = var.dns_delegated ? local.load_balancers : {}

  load_balancer_arn = aws_lb.alb[each.key].arn
  port              = 443
  protocol          = "HTTPS"
  certificate_arn   = aws_acm_certificate_validation.this[each.key].certificate_arn
  # AWS's recommended policy. A listener created without one also accepts TLS 1.0 and 1.1.
  ssl_policy = "ELBSecurityPolicy-TLS13-1-2-Res-PQ-2025-09"

  default_action {
    type = "fixed-response"

    fixed_response {
      content_type = "text/plain"
      status_code  = "404"
    }
  }

  tags = var.tags

  lifecycle {
    # AWS refuses to delete a certificate that a listener uses.
    replace_triggered_by = [aws_acm_certificate.this[each.key].id]
  }
}

resource "aws_lb_listener_rule" "gateway_proxy" {
  for_each = var.dns_delegated ? local.listener_rules : {}

  listener_arn = aws_lb_listener.alb_https[each.value.lb].arn
  priority     = each.value.priority

  dynamic "condition" {
    for_each = each.value.host ? [1] : []
    content {
      host_header {
        values = [local.wildcard_host]
      }
    }
  }

  dynamic "condition" {
    for_each = each.value.grpc ? [1] : []
    content {
      http_header {
        http_header_name = "Content-Type"
        values           = ["application/grpc"]
      }
    }
  }

  dynamic "condition" {
    for_each = each.value.exact_root ? [1] : []
    content {
      path_pattern {
        values = ["/"]
      }
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.gateway_proxy[each.value.tg].arn
  }

  tags = var.tags
}
