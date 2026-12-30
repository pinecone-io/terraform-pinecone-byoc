output "bootstrap_values" {
  description = "Values for the pinecone-byoc-bootstrap release: names, ARNs and flags only. The app version is set at install, not here. Pass it with terraform output -json bootstrap_values. Null in stage 1 of a domain you delegate by hand (environment_dns_delegated)."
  value = local.awaiting_delegation ? null : {
    cluster = {
      cloud               = "aws"
      env                 = local.global_env
      isProd              = local.global_env == "prod"
      domain              = local.environment_name
      region              = var.region
      publicAccessEnabled = var.public_access_enabled
    }
    infraOutputs        = local.pinecone_contract
    targetGroupBindings = module.ingress.gateway_proxy_target_groups
    vpcId               = module.network.vpc_id
    stackCleanup        = { roleArn = module.addons.stack_cleanup_role_arn }
    cpgwUrl             = pineconebyoc_environment.this.api_url
    externalDns         = { roleArn = module.addons.role_arns["external_dns"] }
  }
}

output "aws_controllers_values" {
  description = "Values for the pinecone-byoc-aws-controllers release: the cluster, VPC and IAM roles of the load balancer controller and cluster-autoscaler. Pass it with terraform output -json aws_controllers_values."
  value = {
    aws-load-balancer-controller = {
      clusterName = module.cluster.cluster_name
      region      = var.region
      vpcId       = module.network.vpc_id
      # Anything the controller creates carries the environment's tags.
      defaultTags    = local.tags
      serviceAccount = { annotations = { "eks.amazonaws.com/role-arn" = module.addons.load_balancer_controller_role_arn } }
    }
    cluster-autoscaler = {
      awsRegion     = var.region
      autoDiscovery = { clusterName = module.cluster.cluster_name }
      rbac = {
        serviceAccount = { annotations = { "eks.amazonaws.com/role-arn" = module.addons.role_arns["cluster_autoscaler"] } }
      }
    }
  }
}

output "cluster_name" {
  description = "EKS cluster name, for aws eks update-kubeconfig."
  value       = module.cluster.cluster_name
}

output "region" {
  description = "Region of the environment."
  value       = var.region
}

output "bootstrap_namespace" {
  description = "helm --namespace for the pinecone-byoc-bootstrap release."
  value       = var.bootstrap_namespace
}

output "aws_controllers_namespace" {
  description = "helm --namespace for the pinecone-byoc-aws-controllers release."
  value       = var.aws_controllers_namespace
}

output "environment_name" {
  description = "Registered environment name. Index hosts live under it."
  value       = local.environment_name
}

output "fqdn" {
  description = "Environment FQDN, <environment_name>.<domain>."
  value       = module.dns.fqdn
}

output "name_servers" {
  description = "Name servers of the environment's zone. Pinecone delegates fqdn to them on pinecone.io, the module does in parent_zone_id, and you do on a domain whose zone is elsewhere, before stage 2."
  value       = module.dns.name_servers
}

output "endpoint_service_name" {
  description = "PrivateLink service clients connect their interface endpoints to, with private DNS on. Null in stage 1 of a domain you delegate by hand."
  value       = module.ingress.endpoint_service_name
}
