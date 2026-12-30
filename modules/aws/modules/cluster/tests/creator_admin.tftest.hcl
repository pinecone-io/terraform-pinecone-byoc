mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111122223333:role/mock"
    }
  }
  mock_resource "aws_launch_template" {
    defaults = {
      id = "lt-0123456789abcdef0"
    }
  }
  mock_resource "aws_eks_cluster" {
    defaults = {
      endpoint              = "https://MOCK.gr7.us-east-1.eks.amazonaws.com"
      identity              = [{ oidc = [{ issuer = "https://oidc.eks.us-east-1.amazonaws.com/id/MOCK" }] }]
      certificate_authority = [{ data = "bW9jaw==" }]
    }
  }
  # EKS creates a node group at the control plane's version when none is given.
  mock_resource "aws_eks_node_group" {
    defaults = {
      version = "1.35"
    }
  }
}

variables {
  name_prefix        = "pc"
  environment_slug   = "acme-byoc-ab12"
  kubernetes_version = "1.35"
  eks_addon_versions = { kube_proxy = "v1.35.3-eksbuild.59", vpc_cni = "v1.22.4-eksbuild.8" }
  subnet_ids         = ["subnet-pub-a", "subnet-pub-b", "subnet-priv-a", "subnet-priv-b"]
  node_subnet_ids    = ["subnet-priv-a", "subnet-priv-b"]
  node_pools = [{
    name          = "default"
    instance_type = "m8g.xlarge"
    min_size      = 1
    max_size      = 10
    desired_size  = 3
    disk_size_gb  = 100
    labels        = {}
    taints        = []
  }]
  custom_ami_id                = null
  imds_http_tokens             = "required"
  cluster_admin_principal_arns = []
  tags                         = { "pinecone:managed-by" = "terraform" }

  cluster_endpoint_public_access_cidrs = ["0.0.0.0/0"]
}

run "admins_listed_at_creation_replace_creator_admin" {
  command = plan

  variables {
    cluster_admin_principal_arns = ["arn:aws:iam::111122223333:role/platform-admin"]
  }

  assert {
    condition     = !aws_eks_cluster.this.access_config[0].bootstrap_cluster_creator_admin_permissions && length(aws_eks_access_policy_association.admin) == 1
    error_message = "Listed principals get cluster admin through access entries, and creator admin is off."
  }
}
