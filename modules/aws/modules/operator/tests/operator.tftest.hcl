mock_provider "aws" {
  mock_resource "aws_kms_key" {
    defaults = {
      arn = "arn:aws:kms:us-east-1:111122223333:key/mock"
    }
  }
  mock_resource "aws_iam_role" {
    defaults = {
      arn = "arn:aws:iam::111122223333:role/pc-byoc-operator-ab12"
    }
  }
  mock_resource "aws_iam_policy" {
    defaults = {
      arn = "arn:aws:iam::111122223333:policy/mock"
    }
  }
}

variables {
  name_prefix       = "pc"
  environment_slug  = "acme-byoc-ab12"
  region            = "us-east-1"
  oidc_provider_arn = "arn:aws:iam::111122223333:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/MOCK"
  oidc_issuer       = "oidc.eks.us-east-1.amazonaws.com/id/MOCK"
  node_role_name    = "pc-eks-node-ab12"
  node_role_arn     = "arn:aws:iam::111122223333:role/pc-eks-node-ab12"
  tags              = {}
}

run "operator_resources" {
  command = apply

  assert {
    condition     = aws_s3_bucket.state.bucket == "pc-byoc-state-acme-byoc-ab12" && aws_s3_bucket.state.force_destroy
    error_message = "The operator's state bucket goes with the environment."
  }

  assert {
    condition     = output.backend_url == "s3://pc-byoc-state-acme-byoc-ab12?region=us-east-1&awssdk=v2" && output.secrets_provider == "awskms:///arn:aws:kms:us-east-1:111122223333:key/mock?region=us-east-1"
    error_message = "Stack backend and secrets provider in the format the operator reads."
  }

  assert {
    condition     = jsondecode(aws_iam_role.operator.assume_role_policy).Statement[0].Condition.StringLike["oidc.eks.us-east-1.amazonaws.com/id/MOCK:sub"] == "system:serviceaccount:pulumi-kubernetes-operator:*"
    error_message = "Every service account in the operator namespace may assume the role."
  }

  assert {
    condition     = toset(keys(aws_iam_role_policy_attachment.operator)) == toset(["s3", "kms", "eks"]) && output.operator_role_arn == "arn:aws:iam::111122223333:role/pc-byoc-operator-ab12"
    error_message = "Three policies, and the role is handed out only once they are attached."
  }

  assert {
    condition = [
      for s in jsondecode(aws_iam_role_policy.scaling_groups.policy).Statement : s.Resource
      if anytrue([for a in flatten([s.Action]) : !can(regex(":(Describe|Get)", a))])
    ] == ["arn:aws:autoscaling:*:*:autoScalingGroup:*:autoScalingGroupName/asg-*-acme-byoc-ab12"]
    error_message = "The operator may change only its own cluster's Auto Scaling groups."
  }

  assert {
    condition = [
      for s in concat(flatten([for p in aws_iam_policy.operator : jsondecode(p.policy).Statement]), jsondecode(aws_iam_role_policy.scaling_groups.policy).Statement, jsondecode(aws_iam_role_policy.pass_node_role.policy).Statement) : s.Resource
      if anytrue([for a in flatten([s.Action]) : startswith(a, "iam:Pass") || a == "iam:*"])
    ] == ["arn:aws:iam::111122223333:role/pc-eks-node-ab12"]
    error_message = "The operator may pass the node role and no other."
  }

  assert {
    condition     = jsondecode(aws_iam_role_policy.node_kms.policy).Statement[0].Resource == "arn:aws:kms:us-east-1:111122223333:key/mock" && aws_kms_alias.secrets.name == "alias/pc-byoc-secrets-ab12"
    error_message = "Nodes may use the operator's key, and the alias keeps its existing name."
  }
}
