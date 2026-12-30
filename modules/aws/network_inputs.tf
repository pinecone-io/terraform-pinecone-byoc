locals {
  # The module's own subnets take their ranges from the zones' order. Yours don't.
  network_inputs = var.existing_network == null ? jsonencode({
    availability_zones = var.availability_zones
    cidr_block         = var.cidr_block
    existing_vpc       = try(var.existing_vpc.vpc_id, null)
    }) : jsonencode({
    availability_zones = sort(var.availability_zones)
    existing_network   = concat([var.existing_network.vpc_id], sort(var.existing_network.private_subnet_ids))
  })
}

# Kept from the first install: EKS can't move a cluster to another VPC, and its subnets are in use.
resource "terraform_data" "network_inputs" {
  input = local.network_inputs

  # Until the cluster exists, a failed first apply can still be corrected. Not once it does, even if its nodes fail.
  depends_on = [module.cluster.cluster_name]

  lifecycle {
    ignore_changes = [input]

    postcondition {
      condition     = self.output == local.network_inputs
      error_message = "The environment was built with ${self.output}, and its network can't change to ${local.network_inputs}. Put the inputs back, or destroy the environment and install a new one."
    }
  }
}
