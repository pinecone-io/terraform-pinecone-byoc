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

run "names_and_defaults" {
  command = apply

  assert {
    condition     = aws_iam_instance_profile.node.name == aws_iam_role.node.name && aws_iam_instance_profile.node.role == aws_iam_role.node.name
    error_message = "The app finds the node role's instance profile by the role's name."
  }

  assert {
    condition     = aws_eks_cluster.this.name == "cluster-acme-byoc-ab12" && aws_cloudwatch_log_group.cluster.name == "/aws/eks/cluster-acme-byoc-ab12/cluster"
    error_message = "The cluster takes its name from the log group Terraform owns, so destroy removes the group."
  }

  assert {
    condition     = aws_eks_cluster.this.access_config[0].bootstrap_cluster_creator_admin_permissions && length(aws_eks_access_entry.admin) == 0
    error_message = "No listed principals falls back to creator admin."
  }

  assert {
    condition     = aws_eks_node_group.this["default"].instance_types == tolist(["m8g.xlarge"]) && aws_eks_node_group.this["default"].ami_type == "AL2023_ARM_64_STANDARD"
    error_message = "One instance type per pool, with the AMI type following its architecture."
  }

  assert {
    condition     = aws_eks_node_group.this["default"].node_group_name == "pc-default-ab12" && aws_eks_node_group.this["default"].labels["pinecone.io/managed-by"] == "terraform"
    error_message = "Node groups are named pc-<pool>-<suffix>, and marked as Terraform's, so teardown never counts their nodes as the app's."
  }

  assert {
    condition     = output.default_node_arch == "arm64"
    error_message = "The default pool's architecture is the environment's default."
  }

  assert {
    condition     = output.oidc_issuer == "oidc.eks.us-east-1.amazonaws.com/id/MOCK" && output.base64_encoded_user_data == null
    error_message = "The issuer comes without its scheme, and no user data without a custom AMI."
  }

  assert {
    condition     = aws_launch_template.this["default"].metadata_options[0].http_tokens == "required" && aws_launch_template.this["default"].tag_specifications[0].tags["pinecone:managed-by"] == "terraform"
    error_message = "Nodes require IMDSv2 tokens, and instances carry the module's tags."
  }

  assert {
    condition     = aws_eks_addon.vpc_cni.preserve == true
    error_message = "The CNI must outlive the add-on on destroy, or it can't delete the interfaces it has detached."
  }
}

run "kubernetes_api_limited_to_listed_ranges" {
  command = plan

  variables {
    cluster_endpoint_public_access_cidrs = ["203.0.113.0/24"]
  }

  assert {
    condition     = aws_eks_cluster.this.vpc_config[0].public_access_cidrs == toset(["203.0.113.0/24"]) && aws_eks_cluster.this.vpc_config[0].endpoint_private_access
    error_message = "Only the listed ranges reach the public endpoint, and nodes keep the private one."
  }
}

run "admins_listed_later_keep_the_cluster" {
  command = plan

  variables {
    cluster_admin_principal_arns = ["arn:aws:iam::111122223333:role/platform-admin"]
  }

  assert {
    condition     = aws_eks_cluster.this.access_config[0].bootstrap_cluster_creator_admin_permissions && length(aws_eks_access_policy_association.admin) == 1
    error_message = "Creator admin is read at creation only, so a principal listed later adds an access entry instead of replacing the cluster."
  }
}

run "x86_pool_and_custom_ami" {
  command = apply

  variables {
    custom_ami_id = "ami-0123456789abcdef0"
    node_pools = [{
      name          = "general"
      instance_type = "m7i.xlarge"
      min_size      = 1
      max_size      = 3
      desired_size  = 1
      disk_size_gb  = 50
      labels        = { "pinecone.io/managed-by" = "someone-else", team = "data" }
      taints        = [{ key = "dedicated", value = "x", effect = "NO_SCHEDULE" }]
    }]
  }

  assert {
    condition     = aws_eks_node_group.this["general"].labels["pinecone.io/managed-by"] == "terraform" && aws_eks_node_group.this["general"].labels["team"] == "data"
    error_message = "A pool's own labels reach its nodes, but can't drop the mark teardown relies on."
  }

  assert {
    condition     = aws_eks_node_group.this["general"].ami_type == "CUSTOM" && output.default_node_arch == "amd64"
    error_message = "A custom AMI takes the CUSTOM type, and the first pool's arch is the default."
  }

  assert {
    condition     = strcontains(base64decode(output.base64_encoded_user_data), "apiServerEndpoint: https://MOCK.gr7.us-east-1.eks.amazonaws.com")
    error_message = "nodeadm user data points nodes at the cluster."
  }
}
