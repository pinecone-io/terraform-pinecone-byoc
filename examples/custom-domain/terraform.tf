terraform {
  required_version = ">= 1.11, < 2.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.70.0"
    }
    # Without this entry, provider "pineconebyoc" resolves to hashicorp/pineconebyoc.
    pineconebyoc = {
      source  = "pinecone-io/pineconebyoc"
      version = "~> 0.3.0"
    }
  }

  # State is the only record of what Terraform built, so it lives in a remote backend, encrypted by the
  # bucket's default encryption. The bucket must be versioned, so a lost or broken state is a restore of
  # the previous version.
  backend "s3" {
    bucket       = "pinecone-byoc-111122223333-tfstate"
    key          = "us-east-1/custom-domain/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }
}
