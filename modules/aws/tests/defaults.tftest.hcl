# Plans the module with the version inputs omitted or partly set, as a customer on a BYOC release would.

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
}


run "versions_default_to_the_release" {
  command = plan

  assert {
    condition     = var.kubernetes_version == "1.35" && output.bootstrap_values.infraOutputs.aws_k8s_version == "1.35"
    error_message = "kubernetes_version defaults to the release's version, and the contract carries it."
  }

  assert {
    condition     = local.eks_addon_versions == { kube_proxy = "v1.35.3-eksbuild.59", vpc_cni = "v1.22.4-eksbuild.8", ebs_csi = "v1.67.2-eksbuild.1" }
    error_message = "All three add-ons take the builds the release pins for 1.35."
  }

  assert {
    condition     = var.node_kubernetes_version == null
    error_message = "The base nodes keep their version by default."
  }
}

run "the_add_ons_follow_a_pinned_kubernetes_version" {
  command = plan

  variables {
    kubernetes_version = "1.36"
  }

  assert {
    condition     = local.eks_addon_versions == { kube_proxy = "v1.36.0-eksbuild.58", vpc_cni = "v1.22.4-eksbuild.10", ebs_csi = "v1.67.2-eksbuild.1" }
    error_message = "Bumping kubernetes_version moves all three add-ons to the builds the release pins for it."
  }
}

run "an_override_wins_for_its_add_on_only" {
  command = plan

  variables {
    kubernetes_version = "1.36"
    eks_addon_versions = { kube_proxy = "v1.36.0-eksbuild.60" }
  }

  assert {
    condition     = local.eks_addon_versions.kube_proxy == "v1.36.0-eksbuild.60" && local.eks_addon_versions.vpc_cni == "v1.22.4-eksbuild.10"
    error_message = "An override wins for its add-on, and the other keeps the build pinned for kubernetes_version."
  }
}

run "an_ebs_csi_override_wins_for_it_only" {
  command = plan

  variables {
    kubernetes_version = "1.36"
    eks_addon_versions = { ebs_csi = "v1.67.3-eksbuild.1" }
  }

  assert {
    condition     = local.eks_addon_versions == { kube_proxy = "v1.36.0-eksbuild.58", vpc_cni = "v1.22.4-eksbuild.10", ebs_csi = "v1.67.3-eksbuild.1" }
    error_message = "An EBS CSI override wins for EBS CSI, and the other two keep the builds pinned for kubernetes_version."
  }
}

run "an_unsupported_kubernetes_version" {
  command = plan

  variables {
    kubernetes_version = "1.34"
  }

  expect_failures = [var.kubernetes_version]
}
