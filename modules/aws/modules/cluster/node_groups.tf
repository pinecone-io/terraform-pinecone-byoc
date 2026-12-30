locals {
  user_data = var.custom_ami_id == null ? null : base64encode(<<-EOT
    MIME-Version: 1.0
    Content-Type: multipart/mixed; boundary="==BOUNDARY=="

    --==BOUNDARY==
    Content-Type: application/node.eks.aws

    ---
    apiVersion: node.eks.aws/v1alpha1
    kind: NodeConfig
    spec:
      cluster:
        name: ${aws_eks_cluster.this.id}
        apiServerEndpoint: ${aws_eks_cluster.this.endpoint}
        certificateAuthority: ${aws_eks_cluster.this.certificate_authority[0].data}
        cidr: ${aws_eks_cluster.this.kubernetes_network_config[0].service_ipv4_cidr}
    --==BOUNDARY==--
    EOT
  )
}

resource "aws_launch_template" "this" {
  for_each = local.node_pools

  name                   = "${var.name_prefix}-${each.key}-lt-${local.slug_suffix}"
  image_id               = var.custom_ami_id
  user_data              = local.user_data
  update_default_version = true

  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = each.value.disk_size_gb
      volume_type           = "gp3"
      delete_on_termination = "true"
    }
  }

  metadata_options {
    http_tokens                 = var.imds_http_tokens
    http_put_response_hop_limit = 2
  }

  # Provider default_tags never reach instances or volumes.
  tag_specifications {
    resource_type = "instance"
    tags          = var.tags
  }

  tag_specifications {
    resource_type = "volume"
    tags          = var.tags
  }

  tags = merge(var.tags, { Name = "${var.name_prefix}-${each.key}-lt" })
}

resource "aws_eks_node_group" "this" {
  for_each = local.node_pools

  # The ID is the name, but unknown while the cluster is replaced, so what lives in the cluster is replaced with it.
  cluster_name    = aws_eks_cluster.this.id
  node_group_name = "${var.name_prefix}-${each.key}-${local.slug_suffix}"
  node_role_arn   = local.node_role_arn
  subnet_ids      = var.node_subnet_ids
  # A custom AMI is the version itself: EKS fails a node group that names both.
  version        = var.custom_ami_id == null ? var.node_kubernetes_version : null
  ami_type       = var.custom_ami_id != null ? "CUSTOM" : each.value.arch == "arm64" ? "AL2023_ARM_64_STANDARD" : "AL2023_x86_64_STANDARD"
  instance_types = [each.value.instance_type]

  # Teardown counts every node without this label as the app's, so a pool's own labels can't drop it.
  labels = merge({ "pinecone.io/cell" = var.environment_slug, "pinecone.io/nodepool" = each.key }, each.value.labels, { "pinecone.io/managed-by" = "terraform" })

  dynamic "taint" {
    for_each = each.value.taints

    content {
      key    = taint.value.key
      value  = taint.value.value
      effect = taint.value.effect
    }
  }

  launch_template {
    id      = aws_launch_template.this[each.key].id
    version = aws_launch_template.this[each.key].latest_version
  }

  scaling_config {
    min_size     = each.value.min_size
    desired_size = each.value.desired_size
    max_size     = each.value.max_size
  }

  tags = merge(var.tags, { Name = "${var.name_prefix}-${each.key}" })

  # The cluster autoscaler owns the running size.
  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}
