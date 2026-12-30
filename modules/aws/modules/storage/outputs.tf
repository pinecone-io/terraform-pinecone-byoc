output "bucket_names" {
  description = "Data bucket names by type."
  value       = { for k, b in aws_s3_bucket.this : k => b.bucket }
}

output "storage_integration_role_arn" {
  description = "Role the data importer assumes to read customer buckets."
  value       = aws_iam_role.storage_integration.arn
}
