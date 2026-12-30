#!/usr/bin/env bash
# Checks that nodes keep internet access until they are gone. Run it after init in modules/aws/modules/network.
set -euo pipefail
cd "$(dirname "$0")/../modules/aws/modules/network"

graph="$(terraform graph)"
failed=0
outlives() {
  if grep -qF "\"$2\" -> \"$1\"" <<<"$graph"; then
    echo "ok   $1 is destroyed after $2"
  else
    echo "FAIL $1 can be destroyed before $2" >&2
    failed=1
  fi
}

echo "the VPC CNI calls the EC2 API to delete its interfaces, so its way out stays until the node groups' subnets go"
outlives aws_route.private_nat aws_route_table_association.private
outlives aws_nat_gateway.this aws_route.private_nat
outlives aws_route_table_association.public aws_nat_gateway.this
outlives aws_route.public_internet aws_route_table_association.public
exit "$failed"
