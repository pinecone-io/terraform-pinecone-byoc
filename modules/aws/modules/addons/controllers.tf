# Versioned with the controller chart: the controllers release pins the same version.
resource "aws_iam_role_policy" "load_balancer_controller" {
  name   = aws_iam_role.irsa["load_balancer_controller"].name
  role   = aws_iam_role.irsa["load_balancer_controller"].id
  policy = file("${path.module}/policies/aws-load-balancer-controller-v3.6.0.json")
}

resource "aws_iam_role_policy" "cluster_autoscaler" {
  name = aws_iam_role.irsa["cluster_autoscaler"].name
  role = aws_iam_role.irsa["cluster_autoscaler"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeScalingActivities",
          "autoscaling:DescribeTags",
          "ec2:DescribeInstanceTypes",
          "ec2:DescribeLaunchTemplateVersions",
          "ec2:DescribeImages",
          "ec2:GetInstanceTypesFromInstanceRequirements",
          "eks:DescribeNodegroup",
        ]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["autoscaling:SetDesiredCapacity", "autoscaling:TerminateInstanceInAutoScalingGroup"]
        Resource = "*"
      },
    ]
  })
}
