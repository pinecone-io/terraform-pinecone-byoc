output "role_arns" {
  description = "IRSA role ARNs by component."
  value       = { for k, role in aws_iam_role.irsa : k => role.arn }
}

output "load_balancer_controller_role_arn" {
  description = "The controller's role, read through its policy so the controller never starts without it."
  value       = replace(aws_iam_role.irsa["load_balancer_controller"].arn, "/${aws_iam_role.irsa["load_balancer_controller"].name}", "/${aws_iam_role_policy.load_balancer_controller.role}")
}

output "stack_cleanup_role_arn" {
  description = "The stack cleanup's role, read through its policy so the Job never runs without it."
  value       = replace(aws_iam_role.irsa["stack_cleanup"].arn, "/${aws_iam_role.irsa["stack_cleanup"].name}", "/${aws_iam_role_policy.stack_cleanup.role}")
}

output "amp_ingest_role_arn" {
  description = "The workload role Pinecone's AMP access trusts."
  value       = aws_iam_role.irsa["amp_ingest"].arn
}

output "amp_ingest_role_name" {
  description = "The workload role's name, for the policy that lets it assume Pinecone's role."
  value       = aws_iam_role.irsa["amp_ingest"].name
}
