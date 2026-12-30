resource "aws_iam_role_policy_attachment" "ebs_csi" {
  role       = aws_iam_role.irsa["ebs_csi"].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name                = var.cluster_name
  addon_name                  = "aws-ebs-csi-driver"
  addon_version               = var.ebs_csi_addon_version
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"
  # Read through the attachment, so the driver starts with its policy and destroy removes the add-on first.
  service_account_role_arn = replace(aws_iam_role.irsa["ebs_csi"].arn, "/${aws_iam_role.irsa["ebs_csi"].name}", "/${aws_iam_role_policy_attachment.ebs_csi.role}")

  configuration_values = jsonencode({
    controller = { extraVolumeTags = var.tags }
  })

  tags = var.tags
}
