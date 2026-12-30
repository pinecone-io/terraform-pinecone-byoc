# EKS creates this on first log write and never deletes it. The cluster takes its name from here, so destroy removes it.
resource "aws_cloudwatch_log_group" "cluster" {
  name = "/aws/eks/${substr("cluster-${var.environment_slug}", 0, 100)}/cluster"

  tags = var.tags
}

resource "aws_eks_cluster" "this" {
  name                          = trimsuffix(trimprefix(aws_cloudwatch_log_group.cluster.name, "/aws/eks/"), "/cluster")
  version                       = var.kubernetes_version
  role_arn                      = local.cluster_role_arn
  bootstrap_self_managed_addons = true
  enabled_cluster_log_types     = ["api", "audit", "authenticator", "controllerManager", "scheduler"]

  # Declared so the service CIDR that nodeadm needs for a custom AMI is always in state.
  kubernetes_network_config {
    ip_family = "ipv4"
  }

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = length(var.cluster_admin_principal_arns) == 0
  }

  vpc_config {
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.cluster_endpoint_public_access_cidrs
    subnet_ids              = var.subnet_ids
  }

  tags = var.tags

  # Creator admin is read at creation only: listing a principal later must not replace the cluster.
  lifecycle {
    ignore_changes = [access_config[0].bootstrap_cluster_creator_admin_permissions]
  }
}

resource "aws_iam_openid_connect_provider" "this" {
  url            = aws_eks_cluster.this.identity[0].oidc[0].issuer
  client_id_list = ["sts.amazonaws.com"]

  tags = var.tags
}
