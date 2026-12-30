output "cluster_name" {
  description = "EKS cluster name, cluster-<environment_slug>."
  value       = aws_eks_cluster.this.name
}

output "nodes_ready_cluster_name" {
  description = "The cluster name read through the node groups, for add-ons whose pods need nodes to schedule on."
  value       = one(distinct([for ng in aws_eks_node_group.this : ng.cluster_name]))
}

output "cluster_security_group_id" {
  description = "Security group EKS creates for the control plane and managed nodes. Pods share it."
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "oidc_provider_arn" {
  description = "IAM OIDC provider of the cluster, for IRSA trust."
  value       = aws_iam_openid_connect_provider.this.arn
}

output "oidc_issuer_url" {
  description = "Issuer URL with https://, as Pinecone records it."
  value       = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

output "api_endpoint" {
  description = "Kubernetes API URL, read once the listed admins can call it."
  value       = aws_eks_cluster.this.endpoint
  depends_on  = [aws_eks_access_policy_association.admin]
}

output "api_ca_certificate" {
  description = "PEM CA certificate of the Kubernetes API."
  value       = base64decode(aws_eks_cluster.this.certificate_authority[0].data)
}

output "oidc_issuer" {
  description = "Issuer host and path, without https://, as IAM trust conditions expect it."
  value       = replace(aws_eks_cluster.this.identity[0].oidc[0].issuer, "https://", "")
}

output "node_role_arn" {
  description = "Node role ARN, read through its policy attachments."
  value       = local.node_role_arn
}

output "node_role_name" {
  description = "Node role name, for the policies other submodules attach to it."
  value       = aws_iam_role.node.name
}


output "base64_encoded_user_data" {
  description = "nodeadm user data for a custom AMI. Null without one."
  value       = local.user_data
}

output "default_node_arch" {
  description = "Architecture of the default pool, or the first one, which hosts every binpacked workload."
  value       = try(local.node_pools["default"].arch, local.node_pools[var.node_pools[0].name].arch)
}
