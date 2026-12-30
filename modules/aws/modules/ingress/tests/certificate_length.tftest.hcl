mock_provider "aws" {}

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
  pinecone_hosted        = false
  zone_id                = "Z0000000000000EXAMPLE"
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

run "the_longest_customer_domain_fits_the_certificate" {
  command = plan

  variables {
    domain         = "abcdefghij.abcdefghij.abcdefg.co"
    fqdn           = "aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co"
    delegated_fqdn = "aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co"
  }

  override_resource {
    target = aws_acm_certificate.this["public"]
    values = {
      domain_validation_options = [
        { domain_name = "*.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co", resource_record_name = "_0.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co.", resource_record_type = "CNAME", resource_record_value = "_0.acm-validations.aws." },
        { domain_name = "aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co", resource_record_name = "_1.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co.", resource_record_type = "CNAME", resource_record_value = "_1.acm-validations.aws." },
        { domain_name = "*.svc.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co", resource_record_name = "_2.svc.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co.", resource_record_type = "CNAME", resource_record_value = "_2.acm-validations.aws." },
      ]
    }
  }

  override_resource {
    target = aws_acm_certificate.this["private"]
    values = {
      domain_validation_options = [
        { domain_name = "private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co", resource_record_name = "_0.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co.", resource_record_type = "CNAME", resource_record_value = "_0.acm-validations.aws." },
        { domain_name = "*.svc.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co", resource_record_name = "_1.svc.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co.", resource_record_type = "CNAME", resource_record_value = "_1.acm-validations.aws." },
        { domain_name = "metrics.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co", resource_record_name = "_2.metrics.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co.", resource_record_type = "CNAME", resource_record_value = "_2.acm-validations.aws." },
        { domain_name = "prometheus.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co", resource_record_name = "_3.prometheus.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefg.co.", resource_record_type = "CNAME", resource_record_value = "_3.acm-validations.aws." },
      ]
    }
  }

  assert {
    condition     = length(aws_acm_certificate.this["private"].domain_name) == 64
    error_message = "On a customer's domain the private certificate's first name is private.<fqdn>, and 64 characters fit."
  }
}

run "one_character_more_fails_the_plan" {
  command = plan

  variables {
    domain         = "abcdefghij.abcdefghij.abcdefgh.co"
    fqdn           = "aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co"
    delegated_fqdn = "aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co"
  }

  override_resource {
    target = aws_acm_certificate.this["public"]
    values = {
      domain_validation_options = [
        { domain_name = "*.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co", resource_record_name = "_0.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co.", resource_record_type = "CNAME", resource_record_value = "_0.acm-validations.aws." },
        { domain_name = "aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co", resource_record_name = "_1.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co.", resource_record_type = "CNAME", resource_record_value = "_1.acm-validations.aws." },
        { domain_name = "*.svc.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co", resource_record_name = "_2.svc.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co.", resource_record_type = "CNAME", resource_record_value = "_2.acm-validations.aws." },
      ]
    }
  }

  override_resource {
    target = aws_acm_certificate.this["private"]
    values = {
      domain_validation_options = [
        { domain_name = "private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co", resource_record_name = "_0.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co.", resource_record_type = "CNAME", resource_record_value = "_0.acm-validations.aws." },
        { domain_name = "*.svc.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co", resource_record_name = "_1.svc.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co.", resource_record_type = "CNAME", resource_record_value = "_1.acm-validations.aws." },
        { domain_name = "metrics.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co", resource_record_name = "_2.metrics.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co.", resource_record_type = "CNAME", resource_record_value = "_2.acm-validations.aws." },
        { domain_name = "prometheus.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co", resource_record_name = "_3.prometheus.private.aws-us-east-1-ab12.byoc.abcdefghij.abcdefghij.abcdefgh.co.", resource_record_type = "CNAME", resource_record_value = "_3.acm-validations.aws." },
      ]
    }
  }

  expect_failures = [aws_acm_certificate.this]
}
