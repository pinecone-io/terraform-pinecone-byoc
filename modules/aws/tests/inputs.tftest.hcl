# Preflight checks that live in the code: each refuses a bad input at plan, before anything is created.

# Real, so the cluster token is presigned offline: mock providers refuse ephemeral resources.
provider "aws" {
  alias                       = "eks_auth"
  region                      = "us-east-1"
  access_key                  = "mock"
  secret_key                  = "mock"
  skip_credentials_validation = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

mock_provider "aws" {
  mock_data "aws_caller_identity" {
    defaults = {
      arn = "arn:aws:sts::111122223333:assumed-role/installer/session"
    }
  }
}

mock_provider "pineconebyoc" {}

variables {
  region             = "us-east-1"
  availability_zones = ["us-east-1a", "us-east-1b"]
  kubernetes_version = "1.35"
  eks_addon_versions = { kube_proxy = "v1.35.3-eksbuild.59", vpc_cni = "v1.22.4-eksbuild.8" }
}


run "longest_domain_that_fits_a_certificate" {
  command = plan

  variables {
    domain         = "abcdefghij.abcdefghij.abcdefg.co"
    parent_zone_id = "Z0000000000000EXAMPLE"
  }
}

run "domain_too_long_for_a_certificate" {
  command = plan

  variables {
    domain         = "abcdefghij.abcdefghij.abcdefgh.co"
    parent_zone_id = "Z0000000000000EXAMPLE"
  }

  expect_failures = [var.domain]
}

run "zone_outside_the_region" {
  command = plan

  variables {
    availability_zones = ["us-east-1a", "us-west-2b"]
  }

  expect_failures = [var.availability_zones]
}

run "parent_zone_with_pinecone_domain" {
  command = plan

  variables {
    parent_zone_id = "Z0000000000000EXAMPLE"
  }

  expect_failures = [var.parent_zone_id]
}

run "adopted_subnets_one_per_zone" {
  command = plan

  variables {
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1"]
    }
  }

  expect_failures = [var.existing_network]
}

run "existing_vpc_and_existing_network_together" {
  command = plan

  variables {
    existing_vpc = { vpc_id = "vpc-0123456789abcdef0" }
    existing_network = {
      vpc_id             = "vpc-0123456789abcdef0"
      private_subnet_ids = ["subnet-0aaaaaaaaaaaaaaa1", "subnet-0aaaaaaaaaaaaaaa2"]
    }
  }

  expect_failures = [var.existing_vpc]
}

run "existing_vpc_route_table_for_a_zone_not_deployed" {
  command = plan

  variables {
    existing_vpc = { vpc_id = "vpc-0123456789abcdef0", route_table_ids = { "us-east-1c" = "rtb-0123456789abcdef0" } }
  }

  expect_failures = [var.existing_vpc]
}

run "existing_vpc_id_is_a_vpc_id" {
  command = plan

  variables {
    existing_vpc = { vpc_id = "my-vpc" }
  }

  expect_failures = [var.existing_vpc]
}

run "existing_vpc_route_tables_are_route_table_ids" {
  command = plan

  variables {
    existing_vpc = { vpc_id = "vpc-0123456789abcdef0", route_table_ids = { "us-east-1a" = "main" } }
  }

  expect_failures = [var.existing_vpc]
}

run "pool_sizes_in_order" {
  command = plan

  variables {
    node_pools = [{ name = "default", min_size = 4, desired_size = 3 }]
  }

  expect_failures = [var.node_pools]
}

run "one_instance_type_per_pool" {
  command = plan

  variables {
    node_pools = [{ name = "default", instance_type = "m8g.xlarge,m7g.xlarge" }]
  }

  expect_failures = [var.node_pools]
}

run "reserved_tag_keys" {
  command = plan

  variables {
    tags = { "pinecone:managed-by" = "someone-else" }
  }

  expect_failures = [var.tags]
}

run "addon_versions_are_pinned_builds" {
  command = plan

  variables {
    eks_addon_versions = { kube_proxy = "latest", vpc_cni = "v1.22.4-eksbuild.8" }
  }

  expect_failures = [var.eks_addon_versions]
}

run "ebs_csi_version_is_a_pinned_build" {
  command = plan

  variables {
    eks_addon_versions = { ebs_csi = "v1.67" }
  }

  expect_failures = [var.eks_addon_versions]
}

run "node_version_three_minors_behind" {
  command = plan

  variables {
    kubernetes_version      = "1.36"
    node_kubernetes_version = "1.33"
  }
}

run "node_version_four_minors_behind" {
  command = plan

  variables {
    kubernetes_version      = "1.36"
    node_kubernetes_version = "1.32"
  }

  expect_failures = [var.node_kubernetes_version]
}

run "node_version_ahead_of_the_control_plane" {
  command = plan

  variables {
    kubernetes_version      = "1.35"
    node_kubernetes_version = "1.36"
  }

  expect_failures = [var.node_kubernetes_version]
}

run "node_version_is_a_minor_version" {
  command = plan

  variables {
    node_kubernetes_version = "1.35.2"
  }

  expect_failures = [var.node_kubernetes_version]
}

run "node_version_with_a_custom_ami" {
  command = plan

  variables {
    custom_ami_id           = "ami-0123456789abcdef0"
    node_kubernetes_version = "1.35"
  }

  expect_failures = [var.node_kubernetes_version]
}

run "health_check_interval_below_the_alb_minimum" {
  command = plan

  variables {
    gateway_target_groups = { health_check_interval_seconds = 4 }
  }

  expect_failures = [var.gateway_target_groups]
}

run "healthy_threshold_below_the_alb_minimum" {
  command = plan

  variables {
    gateway_target_groups = { healthy_threshold = 1 }
  }

  expect_failures = [var.gateway_target_groups]
}

run "deregistration_delay_above_the_alb_maximum" {
  command = plan

  variables {
    gateway_target_groups = { deregistration_delay_seconds = 3601 }
  }

  expect_failures = [var.gateway_target_groups]
}

run "privatelink_principals_are_arns" {
  command = plan

  variables {
    endpoint_allowed_principals = ["444455556666"]
  }

  expect_failures = [var.endpoint_allowed_principals]
}

run "kubernetes_api_open_to_no_range" {
  command = plan

  variables {
    cluster_endpoint_public_access_cidrs = []
  }

  expect_failures = [var.cluster_endpoint_public_access_cidrs]
}

run "kubernetes_api_ranges_are_ipv4_cidrs" {
  command = plan

  variables {
    cluster_endpoint_public_access_cidrs = ["203.0.113.7"]
  }

  expect_failures = [var.cluster_endpoint_public_access_cidrs]
}

run "kms_key_in_the_region" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:us-east-1:111122223333:key/1234abcd-12ab-34cd-56ef-1234567890ab"
  }
}

run "kms_multi_region_key" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:us-east-1:111122223333:key/mrk-1234abcd-12ab-34cd-56ef-1234567890ab"
  }
}

run "kms_alias_arn" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:us-east-1:111122223333:alias/pinecone"
  }

  expect_failures = [var.kms_key_arn]
}

run "kms_key_in_another_region" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:eu-west-1:111122223333:key/1234abcd-12ab-34cd-56ef-1234567890ab"
  }

  expect_failures = [var.kms_key_arn]
}

run "kms_arn_prefix_only" {
  command = plan

  variables {
    kms_key_arn = "arn:aws:kms:"
  }

  expect_failures = [var.kms_key_arn]
}

run "eks_addon_override_by_known_key" {
  command = plan

  variables {
    eks_addon_versions = { ebs_csi = "v1.50.1-eksbuild.1" }
  }
}

run "eks_addon_override_with_a_mistyped_key" {
  command = plan

  variables {
    eks_addon_versions = { "vpc-cni" = "v1.22.4-eksbuild.8" }
  }

  expect_failures = [var.eks_addon_versions]
}
