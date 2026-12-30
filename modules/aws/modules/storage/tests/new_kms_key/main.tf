# A root that creates the key and passes it on, so its ARN is unknown when the module is planned.
terraform {
  required_version = ">= 1.11, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 6.0, < 7.0"
    }
  }
}

resource "aws_kms_key" "new" {
  enable_key_rotation = true
}

module "storage" {
  source = "../.."

  name_prefix         = "pc"
  environment_slug    = "acme-byoc-ab12"
  node_role_name      = "pc-eks-node-ab12"
  node_role_arn       = "arn:aws:iam::111122223333:role/pc-eks-node-ab12"
  deletion_protection = true
  kms_key_arn         = aws_kms_key.new.arn
  tags                = {}
}
