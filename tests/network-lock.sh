#!/usr/bin/env bash
# Checks that the network is locked as soon as the cluster exists, even if its nodes then fail.
set -euo pipefail
cd "$(dirname "$0")/.."

root="$(mktemp -d)"
trap 'rm -rf "$root"' EXIT
echo "terraform graph needs a root module with an initialized backend: a copy of examples/public with a local one"
cp examples/public/*.tf "$root"
sed -i.bak "s#\"../../modules/aws\"#\"$PWD/modules/aws\"#" "$root/main.tf"
printf 'terraform {\n  backend "local" {}\n}\n' >"$root/backend_override.tf"
terraform -chdir="$root" init -input=false -no-color >"$root/init.log" 2>&1 || { cat "$root/init.log" >&2; exit 1; }

got="$(terraform -chdir="$root" graph | sed -n 's/.*terraform_data.network_inputs" -> "module.pinecone_byoc.\(.*\)";/\1/p')"
want="module.cluster.aws_eks_cluster.this"
if [ "$got" = "$want" ]; then
  echo "ok   the network lock waits for $want only"
else
  printf 'FAIL the network lock waits for:\n%s\n' "${got:-nothing}" >&2
  exit 1
fi
