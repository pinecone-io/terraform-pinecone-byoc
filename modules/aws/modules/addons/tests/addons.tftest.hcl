mock_provider "aws" {
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111122223333:role/mock"
    }
  }
}

variables {
  name_prefix               = "pc"
  environment_slug          = "acme-byoc-ab12"
  cluster_name              = "cluster-acme-byoc-ab12"
  oidc_provider_arn         = "arn:aws:iam::111122223333:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/MOCK"
  oidc_issuer               = "oidc.eks.us-east-1.amazonaws.com/id/MOCK"
  zone_id                   = "Z0000000000000EXAMPLE"
  aws_controllers_namespace = "kube-system"
  ebs_csi_addon_version     = "v1.67.2-eksbuild.1"
  operator_state_bucket_arn = "arn:aws:s3:::pc-byoc-state-acme-byoc-ab12"
  tags                      = { "pinecone:managed-by" = "terraform" }
}

run "controller_service_accounts" {
  command = apply

  assert {
    condition     = jsondecode(aws_iam_role.irsa["load_balancer_controller"].assume_role_policy).Statement[0].Condition.StringEquals["oidc.eks.us-east-1.amazonaws.com/id/MOCK:sub"] == ["system:serviceaccount:kube-system:aws-lb-controller-sa"]
    error_message = "The controller's trust names kube-system and aws-lb-controller-sa."
  }

  assert {
    condition     = jsondecode(aws_iam_role.irsa["cluster_autoscaler"].assume_role_policy).Statement[0].Condition.StringEquals["oidc.eks.us-east-1.amazonaws.com/id/MOCK:sub"] == ["system:serviceaccount:kube-system:cluster-autoscaler-sa"]
    error_message = "The autoscaler's trust names kube-system and cluster-autoscaler-sa."
  }

  assert {
    condition = jsondecode(aws_iam_role.irsa["stack_cleanup"].assume_role_policy).Statement[0].Condition.StringEquals == {
      "oidc.eks.us-east-1.amazonaws.com/id/MOCK:aud" = "sts.amazonaws.com"
      "oidc.eks.us-east-1.amazonaws.com/id/MOCK:sub" = ["system:serviceaccount:pc-control-plane:pinecone-byoc-stack-cleanup"]
    }
    error_message = "Only the chart's stack cleanup service account may assume the stack cleanup role."
  }

  assert {
    condition = jsondecode(aws_iam_role_policy.stack_cleanup.policy).Statement == [
      {
        Sid       = "ListStackRecords"
        Effect    = "Allow"
        Action    = "s3:ListBucket"
        Resource  = "arn:aws:s3:::pc-byoc-state-acme-byoc-ab12"
        Condition = { StringLike = { "s3:prefix" = [".pulumi/", ".pulumi/*"] } }
      },
      {
        Sid      = "DeleteStackRecords"
        Effect   = "Allow"
        Action   = "s3:DeleteObject"
        Resource = "arn:aws:s3:::pc-byoc-state-acme-byoc-ab12/.pulumi/*"
      },
    ]
    error_message = "The stack cleanup may list and delete under the operator bucket's .pulumi/ prefix, and nothing else."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.load_balancer_controller.policy).Version == "2012-10-17" && aws_iam_role_policy.load_balancer_controller.role == aws_iam_role.irsa["load_balancer_controller"].id
    error_message = "The controller gets the policy pinned with its chart."
  }

  assert {
    condition     = jsondecode(aws_eks_addon.ebs_csi.configuration_values).controller.extraVolumeTags["pinecone:managed-by"] == "terraform"
    error_message = "Volumes the EBS CSI driver creates carry the module's tags."
  }

  assert {
    condition     = aws_eks_addon.ebs_csi.addon_version == "v1.67.2-eksbuild.1"
    error_message = "The EBS CSI add-on runs the pinned build, not the EKS default."
  }

  assert {
    condition     = aws_eks_addon.ebs_csi.resolve_conflicts_on_create == "OVERWRITE" && aws_eks_addon.ebs_csi.resolve_conflicts_on_update == "OVERWRITE"
    error_message = "The EBS CSI add-on overwrites conflicts, as the cluster's add-ons do."
  }
}
