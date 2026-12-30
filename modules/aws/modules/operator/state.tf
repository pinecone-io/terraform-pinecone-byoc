# The operator's Stack state goes with the environment.
resource "aws_s3_bucket" "state" {
  bucket        = local.state_name
  force_destroy = true

  tags = merge(var.tags, { Name = local.state_name })
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = aws_s3_bucket.state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "state" {
  # Read through versioning, so the noncurrent-version rules land after versioning is on.
  bucket = aws_s3_bucket_versioning.state.bucket

  rule {
    id     = "abort-incomplete-multipart"
    status = "Enabled"
    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 2
    }
  }

  rule {
    id     = "expire-old-versions"
    status = "Enabled"
    filter {}

    noncurrent_version_expiration {
      noncurrent_days = 30
    }
  }
}

resource "aws_kms_key" "secrets" {
  description         = "In-cluster operator secrets encryption - ${var.environment_slug}"
  enable_key_rotation = true

  tags = merge(var.tags, { Name = "${var.name_prefix}-byoc-secrets" })
}

resource "aws_kms_alias" "secrets" {
  name          = "alias/${var.name_prefix}-byoc-secrets-${local.slug_suffix}"
  target_key_id = aws_kms_key.secrets.key_id
}
