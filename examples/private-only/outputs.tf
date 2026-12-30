# terraform output reads only root outputs, so the root re-exports what Helm and you need.
output "bootstrap_values" {
  description = "Values for the pinecone-byoc-bootstrap release."
  value       = module.pinecone_byoc.bootstrap_values
}

output "aws_controllers_values" {
  description = "Values for the pinecone-byoc-aws-controllers release."
  value       = module.pinecone_byoc.aws_controllers_values
}

output "cluster_name" {
  description = "EKS cluster name."
  value       = module.pinecone_byoc.cluster_name
}

output "region" {
  description = "Region of the environment."
  value       = module.pinecone_byoc.region
}

output "bootstrap_namespace" {
  description = "Namespace of the pinecone-byoc-bootstrap release."
  value       = module.pinecone_byoc.bootstrap_namespace
}

output "aws_controllers_namespace" {
  description = "Namespace of the pinecone-byoc-aws-controllers release."
  value       = module.pinecone_byoc.aws_controllers_namespace
}

output "environment_name" {
  description = "Registered environment name. Indexes are created on it."
  value       = module.pinecone_byoc.environment_name
}

output "environment_fqdn" {
  description = "The environment's FQDN. On a domain whose zone is outside this account, delegate it to environment_name_servers before stage 2."
  value       = module.pinecone_byoc.fqdn
}

output "environment_name_servers" {
  description = "Name servers of the environment's zone."
  value       = module.pinecone_byoc.name_servers
}

output "endpoint_service_name" {
  description = "PrivateLink service for client endpoints."
  value       = module.pinecone_byoc.endpoint_service_name
}
