mock_provider "aws" {
  mock_resource "aws_acm_certificate" {
    defaults = {
      arn    = "arn:aws:acm:us-east-1:111122223333:certificate/mock"
      status = "FAILED"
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

run "a_refused_certificate_says_how_to_replace_it" {
  command = apply

  expect_failures = [aws_acm_certificate.this]
}
