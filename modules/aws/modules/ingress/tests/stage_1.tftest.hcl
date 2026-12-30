# Stage 1 of a domain the customer delegates by hand. Its own file, so it starts from an empty state.

mock_provider "aws" {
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
  dns_delegated          = false
  gateway_target_groups  = { health_check_interval_seconds = 5, healthy_threshold = 2, deregistration_delay_seconds = 30 }
  tags                   = { "pinecone:managed-by" = "terraform" }

  endpoint_allowed_principals = ["*"]
}

run "before_the_fqdn_is_delegated" {
  command = apply

  assert {
    condition     = length(aws_acm_certificate.this) == 0 && length(aws_route53_record.validation) == 0 && length(aws_acm_certificate_validation.this) == 0 && output.certificate_arns == {}
    error_message = "No certificate is requested before the FQDN resolves, so ACM's validation window doesn't start."
  }

  assert {
    condition     = length(aws_route53_record.caa) == 2
    error_message = "The CAA records only need the zone, so stage 1 creates them."
  }

  assert {
    condition     = length(aws_lb_listener.alb_https) == 0 && length(aws_lb_listener_rule.gateway_proxy) == 0 && length(aws_lb_target_group_attachment.private_alb) == 0
    error_message = "No HTTPS listener without a certificate, and no NLB attachment without the private listener."
  }

  assert {
    condition     = length(aws_vpc_endpoint_service.this) == 0 && length(aws_route53_record.private_dns_verification) == 0 && length(aws_vpc_endpoint_service_private_dns_verification.this) == 0 && length(aws_vpc_endpoint.internal) == 0
    error_message = "No PrivateLink endpoint service or private DNS name to verify yet, and no in-VPC endpoint, which needs them."
  }

  assert {
    condition     = output.endpoint_service_name == null && output.private_dns_name == null && output.internal_endpoint_id == null
    error_message = "Nothing PrivateLink clients need is handed on yet."
  }

  assert {
    condition     = toset(keys(output.gateway_proxy_target_groups)) == toset(["private-http1", "private-http2", "public-http1", "public-http2"]) && length(aws_lb.alb) == 2 && aws_lb.privatelink.internal && aws_lb_target_group.private_alb.port == 443
    error_message = "The load balancers and target groups exist already, so stage 2 only adds what needs the certificates."
  }
}
