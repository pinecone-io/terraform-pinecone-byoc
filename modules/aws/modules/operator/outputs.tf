output "backend_url" {
  description = "Stack spec.backend for the operator's Stacks."
  value       = "s3://${aws_s3_bucket.state.bucket}?region=${var.region}&awssdk=v2"
}

output "secrets_provider" {
  description = "Stack spec.secretsProvider for the operator's Stacks."
  value       = "awskms:///${aws_kms_key.secrets.arn}?region=${var.region}"
}

output "operator_role_arn" {
  description = "Read through the policies, so the operator never starts on a role without them."
  value       = replace(aws_iam_role.operator.arn, "/${aws_iam_role.operator.name}", "/${one(distinct(concat([for a in aws_iam_role_policy_attachment.operator : a.role], [aws_iam_role_policy.pass_node_role.role, aws_iam_role_policy.scaling_groups.role])))}")
}

output "state_bucket_arn" {
  description = "The Stacks' state bucket, whose stack records the chart's drain removes after the app."
  value       = aws_s3_bucket.state.arn
}

output "kms_key_arn" {
  description = "Key that encrypts the Stacks' secrets."
  value       = aws_kms_key.secrets.arn
}
