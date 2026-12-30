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

override_resource {
  target = aws_acm_certificate.this["public"]
  values = {
    arn = "arn:aws:acm:us-east-1:111122223333:certificate/public"
    domain_validation_options = [
      { domain_name = "*.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_a.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_a.acm-validations.aws." },
      { domain_name = "aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_a.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_a.acm-validations.aws." },
      { domain_name = "*.svc.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_b.svc.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_b.acm-validations.aws." },
    ]
  }
}

override_resource {
  target = aws_acm_certificate.this["private"]
  values = {
    arn = "arn:aws:acm:us-east-1:111122223333:certificate/private"
    domain_validation_options = [
      { domain_name = "*.svc.private.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_d.svc.private.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_d.acm-validations.aws." },
      { domain_name = "metrics.private.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_e.metrics.private.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_e.acm-validations.aws." },
      { domain_name = "prometheus.private.aws-us-east-1-ab12.byoc.pinecone.io", resource_record_name = "_f.prometheus.private.aws-us-east-1-ab12.byoc.pinecone.io.", resource_record_type = "CNAME", resource_record_value = "_f.acm-validations.aws." },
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
  domain                 = "pinecone.io"
  pinecone_hosted        = true
  zone_id                = "Z0000000000000EXAMPLE"
  fqdn                   = "aws-us-east-1-ab12.byoc.pinecone.io"
  delegated_fqdn         = "aws-us-east-1-ab12.byoc.pinecone.io"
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

run "pinecone_hosted_domain" {
  command = plan

  assert {
    condition     = aws_acm_certificate.this["private"].domain_name == "*.svc.private.aws-us-east-1-ab12.byoc.pinecone.io"
    error_message = "On Pinecone's domain the private certificate leads with its wildcard."
  }

  assert {
    condition     = !contains(keys(aws_route53_record.validation), "private-private")
    error_message = "No short private name to validate on Pinecone's domain."
  }

  assert {
    condition     = aws_route53_record.caa["private"].name == "private.aws-us-east-1-ab12.byoc.pinecone.io"
    error_message = "The CAA records are in the environment's zone, not in pinecone.io."
  }
}
