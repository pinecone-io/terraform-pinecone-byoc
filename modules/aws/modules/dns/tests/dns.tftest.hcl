mock_provider "aws" {}

variables {
  fqdn = "aws-us-east-1-ab12.byoc.example.com"
  tags = {}
}

run "pinecone_or_external_delegation" {
  command = plan

  assert {
    condition     = aws_route53_zone.this.force_destroy && length(aws_route53_record.delegation) == 0
    error_message = "The zone is force-destroyed, and no NS record without a same-account parent."
  }
}

run "same_account_parent_zone" {
  command = apply

  variables {
    parent_zone_id = "Z0000000000000EXAMPLE"
  }

  assert {
    condition     = aws_route53_record.delegation[0].zone_id == "Z0000000000000EXAMPLE" && aws_route53_record.delegation[0].type == "NS"
    error_message = "The module writes the NS delegation in a same-account parent."
  }
}
