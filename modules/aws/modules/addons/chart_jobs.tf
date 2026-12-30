# Only the app's stack records: the prefix the operator's backend keeps them under, nothing else in the bucket.
resource "aws_iam_role_policy" "stack_cleanup" {
  name = aws_iam_role.irsa["stack_cleanup"].name
  role = aws_iam_role.irsa["stack_cleanup"].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid       = "ListStackRecords"
        Effect    = "Allow"
        Action    = "s3:ListBucket"
        Resource  = var.operator_state_bucket_arn
        Condition = { StringLike = { "s3:prefix" = [".pulumi/", ".pulumi/*"] } }
      },
      {
        Sid      = "DeleteStackRecords"
        Effect   = "Allow"
        Action   = "s3:DeleteObject"
        Resource = "${var.operator_state_bucket_arn}/.pulumi/*"
      },
    ]
  })
}
