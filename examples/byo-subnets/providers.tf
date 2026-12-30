provider "aws" {
  region              = var.region
  allowed_account_ids = [var.account_id]
}

# The same identity as aws, which administers the cluster: the module asks the cluster for the proof
# that registers it. Separate only so tests can run it while mocking aws.
provider "aws" {
  alias               = "eks_auth"
  region              = var.region
  allowed_account_ids = [var.account_id]
}

# Acts as the user logged in to pc: run Terraform through `pc byoc`, which sets PINECONE_ACCESS_TOKEN_FILE.
provider "pineconebyoc" {}
