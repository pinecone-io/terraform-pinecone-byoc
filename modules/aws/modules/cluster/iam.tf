locals {
  # Roles are read through their policy attachments, so EKS gets a role only once it holds its
  # policies, and destroy keeps the policies until the cluster or node group is gone.
  cluster_role_arn = replace(aws_iam_role.cluster.arn, "/${aws_iam_role.cluster.name}", "/${aws_iam_role_policy_attachment.cluster.role}")
  node_role_arn    = replace(aws_iam_role.node.arn, "/${aws_iam_role.node.name}", "/${one(distinct([for a in aws_iam_role_policy_attachment.node : a.role]))}")
}

resource "aws_iam_role" "cluster" {
  name = "${var.name_prefix}-eks-cluster-${local.slug_suffix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "eks.amazonaws.com" }
      Action    = ["sts:AssumeRole", "sts:TagSession"]
    }]
  })

  tags = var.tags
}

resource "aws_iam_role_policy_attachment" "cluster" {
  role       = aws_iam_role.cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_iam_role" "node" {
  name = "${var.name_prefix}-eks-node-${local.slug_suffix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = var.tags
}

# EKS makes a profile per managed node group. The operator's own Auto Scaling groups find this one by the
# role's name.
resource "aws_iam_instance_profile" "node" {
  name = aws_iam_role.node.name
  role = aws_iam_role.node.name

  tags = var.tags
}

# S3 full access is how data-plane pods reach the buckets.
resource "aws_iam_role_policy_attachment" "node" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly",
    "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore",
    "arn:aws:iam::aws:policy/AmazonS3FullAccess",
    "arn:aws:iam::aws:policy/AmazonRoute53FullAccess",
  ])

  role       = aws_iam_role.node.name
  policy_arn = each.value
}
