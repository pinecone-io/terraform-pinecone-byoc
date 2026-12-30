resource "aws_iam_role_policy" "external_dns" {
  name = aws_iam_role.irsa["external_dns"].name
  role = aws_iam_role.irsa["external_dns"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["route53:ChangeResourceRecordSets"]
        Resource = "arn:aws:route53:::hostedzone/${var.zone_id}"
      },
      {
        Effect   = "Allow"
        Action   = ["route53:ListHostedZones", "route53:ListHostedZonesByName", "route53:ListResourceRecordSets", "route53:GetChange"]
        Resource = "*"
      },
    ]
  })
}
