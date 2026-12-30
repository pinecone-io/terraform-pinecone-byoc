mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = { account_id = "444455556666" }
  }
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }
  mock_resource "aws_acm_certificate" {
    defaults = {
      arn = "arn:aws:acm:us-east-1:111122223333:certificate/mock"
    }
  }
  mock_resource "aws_lb" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:loadbalancer/net/mock/0"
    }
  }
  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:targetgroup/mock/0"
    }
  }
  mock_resource "aws_lb_listener" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:listener/app/mock/0/0"
    }
  }
}

override_resource {
  target = aws_lb.alb["private"]
  values = { arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:loadbalancer/app/private/1" }
}

override_resource {
  target = aws_lb_target_group.gateway_proxy["public-http2"]
  values = { arn = "arn:aws:elasticloadbalancing:us-east-1:111122223333:targetgroup/public-http2/3" }
}

override_resource {
  target = aws_acm_certificate.this["public"]
  values = {
    arn = "arn:aws:acm:us-east-1:111122223333:certificate/public"
    domain_validation_options = [
      { domain_name = "*.aws-us-east-1-ab12.byoc.example.com", resource_record_name = "_a.aws-us-east-1-ab12.byoc.example.com.", resource_record_type = "CNAME", resource_record_value = "_a.acm-validations.aws." },
      { domain_name = "aws-us-east-1-ab12.byoc.example.com", resource_record_name = "_a.aws-us-east-1-ab12.byoc.example.com.", resource_record_type = "CNAME", resource_record_value = "_a.acm-validations.aws." },
      { domain_name = "*.svc.aws-us-east-1-ab12.byoc.example.com", resource_record_name = "_b.svc.aws-us-east-1-ab12.byoc.example.com.", resource_record_type = "CNAME", resource_record_value = "_b.acm-validations.aws." },
    ]
  }
}

override_resource {
  target = aws_acm_certificate.this["private"]
  values = {
    arn = "arn:aws:acm:us-east-1:111122223333:certificate/private"
    domain_validation_options = [
      { domain_name = "private.aws-us-east-1-ab12.byoc.example.com", resource_record_name = "_c.private.aws-us-east-1-ab12.byoc.example.com.", resource_record_type = "CNAME", resource_record_value = "_c.acm-validations.aws." },
      { domain_name = "*.svc.private.aws-us-east-1-ab12.byoc.example.com", resource_record_name = "_d.svc.private.aws-us-east-1-ab12.byoc.example.com.", resource_record_type = "CNAME", resource_record_value = "_d.acm-validations.aws." },
      { domain_name = "metrics.private.aws-us-east-1-ab12.byoc.example.com", resource_record_name = "_e.metrics.private.aws-us-east-1-ab12.byoc.example.com.", resource_record_type = "CNAME", resource_record_value = "_e.acm-validations.aws." },
      { domain_name = "prometheus.private.aws-us-east-1-ab12.byoc.example.com", resource_record_name = "_f.prometheus.private.aws-us-east-1-ab12.byoc.example.com.", resource_record_type = "CNAME", resource_record_value = "_f.acm-validations.aws." },
    ]
  }
}

override_resource {
  target = aws_vpc_endpoint_service.this[0]
  values = {
    private_dns_name_configuration = [{ name = "_vpce", type = "TXT", value = "vpce:mock", state = "pendingVerification" }]
  }
}

variables {
  name_prefix            = "pc"
  environment_slug       = "acme-byoc-ab12"
  environment_name       = "aws-us-east-1-ab12.byoc"
  domain                 = "example.com"
  pinecone_hosted        = false
  zone_id                = "Z0000000000000EXAMPLE"
  fqdn                   = "aws-us-east-1-ab12.byoc.example.com"
  delegated_fqdn         = "aws-us-east-1-ab12.byoc.example.com"
  vpc_id                 = "vpc-0123456789abcdef0"
  public_subnet_ids      = ["subnet-pub-a", "subnet-pub-b"]
  private_subnet_ids     = ["subnet-priv-a", "subnet-priv-b"]
  node_security_group_id = "sg-nodes"
  public_access_enabled  = true
  dns_delegated          = true
  gateway_target_groups  = { health_check_interval_seconds = 5, healthy_threshold = 2, deregistration_delay_seconds = 30 }
  tags                   = { "pinecone:managed-by" = "terraform" }

  endpoint_allowed_principals = ["*"]
}

run "terraform_owns_the_load_balancers" {
  command = apply

  assert {
    condition     = toset(keys(aws_lb_target_group.gateway_proxy)) == toset(["private-http1", "private-http2", "public-http1", "public-http2"])
    error_message = "One HTTP/1.1 and one HTTP/2 target group per ALB."
  }

  assert {
    condition     = alltrue([for tg in aws_lb_target_group.gateway_proxy : tg.target_type == "ip" && tg.protocol == "HTTPS" && tg.health_check[0].path == "/"])
    error_message = "gateway-proxy target groups take pod IPs over HTTPS, with a / health check."
  }

  assert {
    condition     = output.gateway_proxy_target_groups["public-http2"] == aws_lb_target_group.gateway_proxy["public-http2"].arn
    error_message = "The chart gets target group ARNs to bind."
  }

  assert {
    condition     = aws_lb.alb["public"].name == "aws-us-east-1-ab12-alb" && aws_lb.alb["private"].name == "aws-us-east-1-ab12-priv-alb"
    error_message = "ALB names take the environment's first label."
  }

  assert {
    condition     = toset(keys(aws_lb_listener_rule.gateway_proxy)) == toset(["private-grpc", "private-root", "private-http1", "public-grpc", "public-http1"])
    error_message = "The no-host / rule exists only on the private ALB."
  }

  assert {
    condition     = aws_lb_target_group.private_alb.name == "acme-byoc-ab12-tg" && aws_lb.privatelink.name == "pc-nlb-ab12"
    error_message = "The NLB target group takes the environment slug, every other suffix its last four characters."
  }

  assert {
    condition     = aws_lb_target_group_attachment.private_alb[0].target_id == aws_lb.alb["private"].arn
    error_message = "The NLB target group holds the private ALB."
  }

  assert {
    condition     = aws_lb_target_group.private_alb.port == aws_lb_listener.alb_https["private"].port && aws_lb_target_group_attachment.private_alb[0].port == aws_lb_listener.alb_https["private"].port
    error_message = "The NLB target group and attachment take their port from the private listener, which orders destroy."
  }
}

run "gateway_target_groups_shorten_the_gap" {
  command = plan

  assert {
    condition     = alltrue([for tg in aws_lb_target_group.gateway_proxy : tg.health_check[0].interval == 5 && tg.health_check[0].timeout == 4 && tg.health_check[0].healthy_threshold == 2 && tg.deregistration_delay == "30"])
    error_message = "gateway-proxy's target groups check every 5 seconds, with a timeout below the interval, and drain in 30."
  }

  assert {
    condition     = aws_lb_target_group.private_alb.port == aws_lb_listener.alb_https["private"].port && aws_lb_target_group.private_alb.target_type == "alb"
    error_message = "The NLB's target group keeps its port from the private listener, so destroy still frees the listener first."
  }
}

run "slower_checks_keep_the_five_second_timeout" {
  command = plan

  variables {
    gateway_target_groups = { health_check_interval_seconds = 15, healthy_threshold = 3, deregistration_delay_seconds = 300 }
  }

  assert {
    condition     = alltrue([for tg in aws_lb_target_group.gateway_proxy : tg.health_check[0].interval == 15 && tg.health_check[0].timeout == 5 && tg.health_check[0].healthy_threshold == 3 && tg.deregistration_delay == "300"])
    error_message = "The inputs reach every gateway target group."
  }
}

run "private_alb_admits_only_the_nlb" {
  command = apply

  assert {
    condition     = aws_vpc_security_group_ingress_rule.private_alb_from_nlb.cidr_ipv4 == null && aws_vpc_security_group_ingress_rule.private_alb_from_nlb.referenced_security_group_id == aws_security_group.nlb.id
    error_message = "The private ALB admits only the NLB security group."
  }

  assert {
    condition     = toset(aws_lb.alb["private"].security_groups) == toset([aws_security_group.private_alb.id, aws_security_group.lb_backend.id])
    error_message = "The private ALB carries only its NLB-only group and the backend group."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.lb_backend_to_pods.security_group_id == "sg-nodes" && aws_vpc_security_group_ingress_rule.lb_backend_to_pods.from_port == 8443
    error_message = "Terraform alone opens the pods to the load balancers' backend group."
  }

  assert {
    condition     = length(aws_route53_record.ingress) == 1 && aws_route53_record.ingress[0].name == "ingress.aws-us-east-1-ab12.byoc.example.com"
    error_message = "Only the public ingress name, no private-ingress name."
  }

  assert {
    condition     = toset(keys(aws_route53_record.service)) == toset(["*.svc", "metrics", "prometheus"]) && alltrue([for r in aws_route53_record.service : r.records == toset(["ingress.aws-us-east-1-ab12.byoc.example.com"])])
    error_message = "The public service names point at the public ingress name."
  }
}

run "listeners_refuse_tls_below_1_2" {
  command = plan

  assert {
    condition     = length(aws_lb_listener.alb_https) == 2 && alltrue([for l in aws_lb_listener.alb_https : startswith(l.ssl_policy, "ELBSecurityPolicy-TLS13-1-2-")])
    error_message = "The public and private listeners accept TLS 1.2 and 1.3 only."
  }
}

run "certificates_and_privatelink" {
  command = apply

  assert {
    condition     = toset(keys(aws_route53_record.validation)) == toset(["public-apex", "public-svc", "private-private", "private-svc", "private-metrics", "private-prometheus"])
    error_message = "One validation record per base name, keyed by a label the plan knows before the environment has a name."
  }

  assert {
    condition     = aws_route53_record.validation["private-metrics"].name == "_e.metrics.private.aws-us-east-1-ab12.byoc.example.com."
    error_message = "Each record carries the validation option of its own name."
  }

  assert {
    condition     = aws_acm_certificate.this["private"].domain_name == "private.aws-us-east-1-ab12.byoc.example.com"
    error_message = "On a customer's domain the private certificate leads with the short name."
  }

  assert {
    condition     = aws_vpc_endpoint_service.this[0].private_dns_name == "*.private.aws-us-east-1-ab12.byoc.example.com" && aws_vpc_endpoint_service_private_dns_verification.this[0].wait_for_verification
    error_message = "The private DNS name is verified during apply."
  }

  assert {
    condition     = aws_vpc_endpoint.internal[0].private_dns_enabled && aws_vpc_endpoint.internal[0].security_group_ids == toset(["sg-nodes"]) && aws_vpc_endpoint.internal[0].service_name == aws_vpc_endpoint_service.this[0].service_name
    error_message = "The in-VPC endpoint sits on the node security group, with private DNS."
  }
}

run "who_may_issue_certificates" {
  command = plan

  assert {
    condition     = { for k, r in aws_route53_record.caa : k => r.name } == { apex = "aws-us-east-1-ab12.byoc.example.com", private = "private.aws-us-east-1-ab12.byoc.example.com" }
    error_message = "The public and the private names each have a CAA record above them in the environment's zone."
  }

  assert {
    condition = { for k, r in aws_route53_record.caa : k => r.records } == {
      apex    = toset(["0 issue \"amazon.com\""])
      private = toset(["0 issue \"amazon.com\"", "0 issue \"letsencrypt.org\""])
    }
    error_message = "Only Amazon may issue for the public names. Let's Encrypt may too for the private ones, which the gateway's certificate covers."
  }
}

run "privatelink_open_to_every_account" {
  command = plan

  assert {
    condition     = aws_vpc_endpoint_service.this[0].allowed_principals == toset(["*"])
    error_message = "The wildcard is passed on by itself."
  }
}

run "privatelink_for_this_account_only" {
  command = plan

  variables {
    endpoint_allowed_principals = []
  }

  assert {
    condition     = aws_vpc_endpoint_service.this[0].allowed_principals == toset(["arn:aws:iam::${data.aws_caller_identity.this.account_id}:root"])
    error_message = "With no one listed, only this account connects."
  }
}

run "privatelink_for_listed_accounts" {
  command = plan

  variables {
    endpoint_allowed_principals = ["arn:aws:iam::111122223333:root"]
  }

  assert {
    condition     = aws_vpc_endpoint_service.this[0].allowed_principals == toset(["arn:aws:iam::${data.aws_caller_identity.this.account_id}:root", "arn:aws:iam::111122223333:root"])
    error_message = "Listed accounts are added to this one, which the in-VPC endpoint connects from."
  }
}

run "private_only" {
  command = plan

  variables {
    public_access_enabled = false
  }

  assert {
    condition     = keys(aws_lb.alb) == ["private"] && length(aws_security_group.public_alb) == 0 && length(aws_route53_record.ingress) == 0 && length(aws_route53_record.service) == 0
    error_message = "No public ALB, security group, ingress name or service names without public access."
  }

  assert {
    condition     = toset(keys(aws_lb_target_group.gateway_proxy)) == toset(["private-http1", "private-http2"])
    error_message = "Only the private target groups, so the chart binds only those."
  }
}
