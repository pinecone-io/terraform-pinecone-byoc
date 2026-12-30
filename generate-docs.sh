#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./generate-docs.sh [--check]

Writes the inputs, outputs and resources of every module into its README.md, between the
BEGIN_TF_DOCS and END_TF_DOCS markers, with .terraform-docs.yml. --check changes nothing and fails
when a README is out of date. Runs terraform-docs in docker, so every machine renders the same.
EOF
}

check=
case "${1:-}" in
  -h | --help) usage; exit 0 ;;
  --check) check=--output-check ;;
  "") ;;
  *) usage >&2; exit 2 ;;
esac

root="$(cd "$(dirname "$0")" && pwd)"
cd "$root"

image=quay.io/terraform-docs/terraform-docs:0.20.0
failed=0
for dir in modules/aws modules/aws/modules/*; do
  if ! out="$(docker run --rm -u "$(id -u):$(id -g)" -v "$root":/w -w /w "$image" --config .terraform-docs.yml ${check:+"$check"} "$dir" 2>&1)"; then
    printf '%s\n' "$out" >&2
    echo "FAIL $dir/README.md is out of date: run ./generate-docs.sh" >&2
    failed=1
  fi
done
if [ "$failed" = 0 ]; then
  if [ -n "$check" ]; then echo "ok   every module README is up to date"; else echo "ok   module READMEs written"; fi
fi
exit "$failed"
