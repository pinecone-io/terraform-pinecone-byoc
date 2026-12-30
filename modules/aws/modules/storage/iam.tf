resource "aws_iam_role" "storage_integration" {
  name = "${var.name_prefix}-storage-integration-${local.slug_suffix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = {
      Sid       = "AllowAccountRoles"
      Effect    = "Allow"
      Principal = { AWS = "arn:${local.partition}:iam::${local.account_id}:root" }
      Action    = "sts:AssumeRole"
    }
  })

  tags = merge(var.tags, { Name = "${var.name_prefix}-storage-integration" })
}

resource "aws_iam_role_policy" "storage_integration" {
  name = "${var.name_prefix}-storage-integration-${local.slug_suffix}"
  role = aws_iam_role.storage_integration.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["s3:ListBucket", "s3:GetObject"]
      Resource = "*"
    }]
  })
}

# A list of statements, not a count: the key's ARN is unknown at plan when the same root creates the key.
resource "aws_iam_role_policy" "node_assume_role" {
  name = "${var.name_prefix}-ec2-allow-assume-role-${local.slug_suffix}"
  role = var.node_role_name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [{
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = "arn:aws:iam::*:role/*"
      }],
      [for arn in [var.kms_key_arn] : {
        Effect   = "Allow"
        Action   = ["kms:Encrypt", "kms:Decrypt", "kms:ReEncrypt*", "kms:GenerateDataKey*", "kms:DescribeKey"]
        Resource = arn
      } if arn != null],
    )
  })
}
