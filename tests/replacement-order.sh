#!/usr/bin/env bash
# Checks the order in which a replaced cluster or certificate is planned. Run it after init in modules/aws.
set -euo pipefail
cd "$(dirname "$0")/../modules/aws"

plans="$(mktemp)"
trap 'rm -f "$plans"' EXIT
terraform test -filter=tests/replacement.tftest.hcl -verbose -json >"$plans" || { jq -r 'select(."@level" == "error") | ."@message"' "$plans" >&2; exit 1; }

failed=0
expect() {
  local run="$1" want="$2" address="$3" got
  got="$(jq -r --arg run "$run" --arg address "$address" 'select(.type == "test_plan" and ."@testrun" == $run) | .test_plan.resource_changes[]
    | select(.address == $address) | if .change.after_unknown.domain_name == true or .change.after_unknown.cluster_name == true then "new name" else .change.actions | join(",") end' "$plans")"
  if [ "$got" = "$want" ]; then
    echo "ok   $run: $address: $want"
  else
    echo "FAIL $run: $address: want $want, got ${got:-nothing}" >&2
    failed=1
  fi
}

echo "the names of the cluster and the registration can't exist twice, so each goes before it comes back"
expect replace_cluster delete,create module.cluster.aws_eks_cluster.this
expect replace_cluster delete,create pineconebyoc_environment.this
echo "AWS refuses to delete a cluster that has node groups, and deletes its add-ons with it"
expect replace_cluster "new name" 'module.cluster.aws_eks_node_group.this["default"]'
expect replace_cluster "new name" module.cluster.aws_eks_addon.vpc_cni
expect replace_cluster "new name" module.cluster.aws_eks_addon.kube_proxy
echo "listeners use the certificates, so a new registration keeps them"
expect replace_cluster no-op 'module.ingress.aws_acm_certificate.this["public"]'
expect replace_cluster no-op 'module.ingress.aws_acm_certificate.this["private"]'
echo "AWS refuses to delete a certificate in use, so its listener goes with it"
expect replace_certificate delete,create 'module.ingress.aws_acm_certificate.this["public"]'
expect replace_certificate delete,create 'module.ingress.aws_lb_listener.alb_https["public"]'
exit "$failed"
