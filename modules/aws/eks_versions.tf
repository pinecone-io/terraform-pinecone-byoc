locals {
  # The add-on builds this release pins for each Kubernetes minor it supports. Pinned, not looked up
  # with most_recent, so the add-ons move only with kubernetes_version or an override. EBS CSI too:
  # a build fixed at creation falls out of AWS's supported range after a few bumps.
  eks_addon_builds = {
    "1.35" = { kube_proxy = "v1.35.3-eksbuild.59", vpc_cni = "v1.22.4-eksbuild.8", ebs_csi = "v1.67.2-eksbuild.1" }
    "1.36" = { kube_proxy = "v1.36.0-eksbuild.58", vpc_cni = "v1.22.4-eksbuild.10", ebs_csi = "v1.67.2-eksbuild.1" }
  }

  eks_addon_versions = {
    kube_proxy = coalesce(lookup(var.eks_addon_versions, "kube_proxy", null), local.eks_addon_builds[var.kubernetes_version].kube_proxy)
    vpc_cni    = coalesce(lookup(var.eks_addon_versions, "vpc_cni", null), local.eks_addon_builds[var.kubernetes_version].vpc_cni)
    ebs_csi    = coalesce(lookup(var.eks_addon_versions, "ebs_csi", null), local.eks_addon_builds[var.kubernetes_version].ebs_csi)
  }
}
