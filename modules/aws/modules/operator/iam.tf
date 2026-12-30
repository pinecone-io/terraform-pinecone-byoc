resource "aws_iam_role" "operator" {
  name = "${var.name_prefix}-byoc-operator-${local.slug_suffix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = var.oidc_provider_arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = { "${var.oidc_issuer}:aud" = "sts.amazonaws.com" }
        StringLike   = { "${var.oidc_issuer}:sub" = "system:serviceaccount:${var.operator_namespace}:*" }
      }
    }]
  })

  tags = merge(var.tags, { Name = "${var.name_prefix}-byoc-operator" })
}

# The EKS policy is how the operator creates the database's node groups.
resource "aws_iam_policy" "operator" {
  for_each = {
    s3 = {
      description = "In-cluster operator: state bucket access"
      statement = {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:ListBucket", "s3:GetBucketLocation"]
        Resource = [aws_s3_bucket.state.arn, "${aws_s3_bucket.state.arn}/*"]
      }
    }
    kms = {
      description = "In-cluster operator: secrets encryption key"
      statement = {
        Effect   = "Allow"
        Action   = ["kms:Encrypt", "kms:Decrypt", "kms:GenerateDataKey", "kms:DescribeKey"]
        Resource = aws_kms_key.secrets.arn
      }
    }
    eks = {
      description = "In-cluster operator: database node group management"
      statement = {
        Effect = "Allow"
        Action = [
          "eks:Describe*",
          "eks:CreateNodegroup",
          "eks:DeleteNodegroup",
          "eks:ListNodegroups",
          "eks:UpdateNodegroupConfig",
          "eks:UpdateNodegroupVersion",
          "eks:TagResource",
          "eks:UntagResource",
          "ec2:Describe*",
          "ec2:CreateLaunchTemplate",
          "ec2:CreateLaunchTemplateVersion",
          "ec2:ModifyLaunchTemplate",
          "ec2:DeleteLaunchTemplate",
          "ec2:RunInstances",
          "ec2:CreateTags",
          "ec2:DeleteTags",
          "autoscaling:CreateOrUpdateTags",
          "autoscaling:DescribeTags",
          "autoscaling:DeleteTags",
          "iam:GetRole",
          "iam:ListAttachedRolePolicies",
        ]
        Resource = "*"
      }
    }
  }

  name        = "${var.name_prefix}-byoc-operator-${each.key}-${local.slug_suffix}"
  description = each.value.description
  policy      = jsonencode({ Version = "2012-10-17", Statement = [each.value.statement] })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "operator" {
  for_each = aws_iam_policy.operator

  role       = aws_iam_role.operator.name
  policy_arn = each.value.arn
}

# On this role only: with ec2:RunInstances, passing any role would let the operator act as every role in the
# account that EC2 may assume.
resource "aws_iam_role_policy" "pass_node_role" {
  name = "${var.name_prefix}-byoc-operator-pass-node-role-${local.slug_suffix}"
  role = aws_iam_role.operator.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "iam:PassRole"
      Resource = var.node_role_arn
    }]
  })
}

# An EKS managed node group can't keep AWS from terminating a node it picks itself, so the operator runs the
# query executors' nodes in Auto Scaling groups of its own.
resource "aws_iam_role_policy" "scaling_groups" {
  name = "${var.name_prefix}-byoc-operator-scaling-groups-${local.slug_suffix}"
  role = aws_iam_role.operator.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:CreateAutoScalingGroup",
          "autoscaling:UpdateAutoScalingGroup",
          "autoscaling:DeleteAutoScalingGroup",
          "autoscaling:SuspendProcesses",
          "autoscaling:ResumeProcesses",
        ]
        Resource = "arn:aws:autoscaling:*:*:autoScalingGroup:*:autoScalingGroupName/asg-*-${var.environment_slug}"
      },
      {
        Effect   = "Allow"
        Action   = ["autoscaling:DescribeAutoScalingGroups", "autoscaling:DescribeScalingActivities"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = "ssm:GetParameters"
        Resource = "arn:aws:ssm:*::parameter/aws/service/eks/optimized-ami/*"
      },
    ]
  })
}

resource "aws_iam_role_policy" "node_kms" {
  name = "${var.name_prefix}-ec2-allow-kms-${local.slug_suffix}"
  role = var.node_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["kms:Encrypt", "kms:Decrypt", "kms:GenerateDataKey", "kms:DescribeKey"]
      Resource = aws_kms_key.secrets.arn
    }]
  })
}
