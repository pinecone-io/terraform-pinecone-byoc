locals {
  slug_suffix = substr(var.environment_slug, length(var.environment_slug) - 4, 4)

  # Role names, service accounts and trusts as the in-cluster components expect them.
  irsa_roles = {
    load_balancer_controller = {
      name             = "${var.name_prefix}-alb-controller-${local.slug_suffix}"
      check_audience   = true
      service_accounts = ["${var.aws_controllers_namespace}:aws-lb-controller-sa"]
    }
    cluster_autoscaler = {
      name             = "${var.name_prefix}-cluster-autoscaler-${local.slug_suffix}"
      check_audience   = false
      service_accounts = ["${var.aws_controllers_namespace}:cluster-autoscaler-sa"]
    }
    ebs_csi = {
      name             = "${var.name_prefix}-ebs-csi-${local.slug_suffix}"
      check_audience   = true
      service_accounts = ["kube-system:ebs-csi-controller-sa"]
    }
    external_dns = {
      name             = "${var.name_prefix}-external-dns-${local.slug_suffix}"
      check_audience   = false
      service_accounts = ["gloo-system:external-dns", "gloo-system:certmanager-certgen"]
    }
    amp_ingest = {
      name             = "${var.name_prefix}-amp-ingest-${local.slug_suffix}"
      check_audience   = false
      service_accounts = ["prometheus:amp-iamproxy-ingest-service-account"]
    }
    stack_cleanup = {
      name             = "${var.name_prefix}-stack-cleanup-${local.slug_suffix}"
      check_audience   = true
      service_accounts = [var.stack_cleanup_service_account]
    }
  }
}

resource "aws_iam_role" "irsa" {
  for_each = local.irsa_roles

  name = each.value.name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = var.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = merge(
          each.value.check_audience ? { "${var.oidc_issuer}:aud" = "sts.amazonaws.com" } : {},
          { "${var.oidc_issuer}:sub" = [for sa in each.value.service_accounts : "system:serviceaccount:${sa}"] },
        )
      }
    }]
  })

  tags = merge(var.tags, { Name = each.value.name })
}
