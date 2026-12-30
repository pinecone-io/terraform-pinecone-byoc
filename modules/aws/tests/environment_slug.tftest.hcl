# The chart derives the same slug and tests it on these cases, with these results.
# Real, so the cluster token is presigned offline: mock providers refuse ephemeral resources.
provider "aws" {
  alias                       = "eks_auth"
  region                      = "us-east-1"
  access_key                  = "mock"
  secret_key                  = "mock"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      arn = "arn:aws:sts::111122223333:assumed-role/installer/session"
    }
  }
}
mock_provider "pineconebyoc" {}

variables {
  region             = "us-east-1"
  availability_zones = ["us-east-1a", "us-east-1b"]
  kubernetes_version = "1.35"
  eks_addon_versions = { kube_proxy = "v1.35.3-eksbuild.59", vpc_cni = "v1.22.4-eksbuild.8" }
}


run "an_org_name_with_a_hyphen" {
  command = plan

  override_resource {
    target          = pineconebyoc_environment_name.this
    override_during = plan
    values          = { org_name = "pinecone-official", name = "aws-us-east-1-ab12.byoc" }
  }

  assert {
    condition     = output.cluster_name == "cluster-pineconeofficial-byoc-ab12"
    error_message = "For \"pinecone-official\" and aws-us-east-1-ab12.byoc the environment slug is pineconeofficial-byoc-ab12."
  }
}

run "an_org_name_with_spaces_and_punctuation" {
  command = plan

  override_resource {
    target          = pineconebyoc_environment_name.this
    override_during = plan
    values          = { org_name = "Acme Corp, Inc.", name = "aws-us-east-1-ab12.byoc" }
  }

  assert {
    condition     = output.cluster_name == "cluster-acmecorpinc-byoc-ab12"
    error_message = "For \"Acme Corp, Inc.\" and aws-us-east-1-ab12.byoc the environment slug is acmecorpinc-byoc-ab12."
  }
}

run "a_long_org_name_cut_at_16_characters" {
  command = plan

  override_resource {
    target          = pineconebyoc_environment_name.this
    override_during = plan
    values          = { org_name = "The Extremely Long Organization Name of 2026", name = "aws-eu-west-1-9z0q.byoc" }
  }

  assert {
    condition     = output.cluster_name == "cluster-theextremelylong-byoc-9z0q"
    error_message = "For \"The Extremely Long Organization Name of 2026\" and aws-eu-west-1-9z0q.byoc the environment slug is theextremelylong-byoc-9z0q."
  }
}

run "an_org_name_with_accents_and_cjk" {
  command = plan

  override_resource {
    target          = pineconebyoc_environment_name.this
    override_during = plan
    values          = { org_name = "Société Générale Ünïcødé 東京 GmbH", name = "aws-us-west-2-0x7f.byoc" }
  }

  assert {
    condition     = output.cluster_name == "cluster-socitgnralencdgm-byoc-0x7f"
    error_message = "For \"Société Générale Ünïcødé 東京 GmbH\" and aws-us-west-2-0x7f.byoc the environment slug is socitgnralencdgm-byoc-0x7f."
  }
}

run "an_org_name_with_a_dotted_capital_i" {
  command = plan

  override_resource {
    target          = pineconebyoc_environment_name.this
    override_during = plan
    values          = { org_name = "İstanbul Veri A.Ş.", name = "aws-ap-south-1-k3l4.byoc" }
  }

  assert {
    condition     = output.cluster_name == "cluster-istanbulveria-byoc-k3l4"
    error_message = "For \"İstanbul Veri A.Ş.\" and aws-ap-south-1-k3l4.byoc the environment slug is istanbulveria-byoc-k3l4."
  }
}
