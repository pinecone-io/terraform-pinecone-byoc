#!/usr/bin/env bash
set -euo pipefail

all_suites=(secrets fmt terraform tflint docs trivy links policies scripts)

usage() {
  cat <<EOF
Usage: ci/check.sh [suite...]

Every offline check, as CI runs them. No suite runs them all, in this order:
  ${all_suites[*]}

secrets     gitleaks with .gitleaks.toml, over the branch's history and the working tree (docker)
fmt         terraform fmt -check on every tracked .tf, .tfvars and .tftest.hcl file
terraform   init, validate and test with mock providers in every module and example
tflint      tflint with .tflint.hcl, recursively
docs        terraform-docs drift in every module README (docker)
trivy       trivy config scan of the Terraform, with .trivyignore (docker)
links       tests/doc-links.sh
policies    each vendored IAM policy is byte for byte its upstream release's
scripts     shellcheck and actionlint
EOF
}

suites=()
for arg in "$@"; do
  case "$arg" in
    -h | --help) usage; exit 0 ;;
    *)
      [[ " ${all_suites[*]} " == *" $arg "* ]] || { usage >&2; exit 2; }
      suites+=("$arg")
      ;;
  esac
done
[ "${#suites[@]}" -gt 0 ] || suites=("${all_suites[@]}")

root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"

export TF_PLUGIN_CACHE_DIR="${TF_PLUGIN_CACHE_DIR:-$root/.local/plugin-cache}"
export TF_PLUGIN_CACHE_MAY_BREAK_DEPENDENCY_LOCK_FILE=true
export TF_IN_AUTOMATION=1
mkdir -p "$TF_PLUGIN_CACHE_DIR"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

trivy_image=aquasec/trivy:0.76.1
gitleaks_image=ghcr.io/gitleaks/gitleaks:v8.30.1
actionlint_version=v1.7.12

step() { printf '\n== %s\n' "$*"; }
need() { command -v "$1" >/dev/null || { echo "missing: $1" >&2; exit 1; }; }

echo "no AWS or Pinecone calls: mock providers only"

init_dir() {
  local cli="$1" attempt
  rm -f .terraform.lock.hcl
  for attempt in 1 2 3; do
    "$cli" init -backend=false -input=false -no-color >"$work/init.log" 2>&1 && return 0
    [ "$attempt" = 3 ] && { cat "$work/init.log" >&2; return 1; }
    echo "$cli init failed, likely a provider download, retrying ($attempt of 3)"
  done
}

validate_and_test() {
  local cli="$1" dir
  shift
  for dir in "$@"; do
    step "$cli $dir"
    (
      cd "$dir"
      if [[ "$dir" == examples/* ]]; then
        echo "setting aside $dir's own .terraform and lock file, an install may use them, and restoring the lock file after"
        export TF_DATA_DIR="$work/data/$cli/$dir"
        mkdir -p "$TF_DATA_DIR"
        [ ! -f .terraform.lock.hcl ] || mv .terraform.lock.hcl "$TF_DATA_DIR/install.lock.hcl"
        trap 'rm -f .terraform.lock.hcl; [ ! -f "$TF_DATA_DIR/install.lock.hcl" ] || mv "$TF_DATA_DIR/install.lock.hcl" .terraform.lock.hcl' EXIT
      fi
      init_dir "$cli"
      if [ "$dir" = modules/aws ]; then
        echo "skipping validate: it refuses the ephemeral on the aws.eks_auth alias outside a root; its tests and every example validate it"
      else
        "$cli" validate -no-color
      fi
      [ -d tests ] || exit 0
      local args=(-no-color) log="$work/test.log"
      if [ -f terraform.tfvars.example ]; then
        echo "testing with terraform.tfvars.example, so the shipped values stay valid"
        args+=(-var-file=terraform.tfvars.example)
      fi
      if "$cli" test "${args[@]}" >"$log" 2>&1; then
        grep -E '^(  run |Success)' "$log"
      else
        echo "$cli test failed in $dir, its full output:"
        cat "$log"
        exit 1
      fi
    )
  done
}

tf_dirs=(. modules/aws/modules/* modules/aws examples/*)

suite_secrets() {
  need docker
  step "secret scan"
  local common tree="$work/tree"
  common="$(git rev-parse --path-format=absolute --git-common-dir)"
  echo "the branch's history, with the git directory mounted at its own path so a worktree resolves"
  docker run --rm -v "$common":"$common":ro -v "$root":"$root":ro -w "$root" "$gitleaks_image" \
    git --no-banner --redact --config .gitleaks.toml --log-opts=HEAD .
  echo "the working tree as git sees it: tracked and untracked files, never ignored ones such as a kubeconfig"
  mkdir -p "$tree"
  git ls-files -z --cached --others --exclude-standard |
    while IFS= read -r -d '' f; do [ ! -e "$f" ] || printf '%s\0' "$f"; done |
    tar -cf - --null -T - | tar -xf - -C "$tree"
  docker run --rm -v "$tree":/tree:ro "$gitleaks_image" dir --no-banner --redact --config /tree/.gitleaks.toml /tree
  echo "ok   gitleaks: no leaks in the history or the working tree"
}

suite_fmt() {
  need terraform
  step "terraform fmt"
  echo "only tracked and unignored files: an install's own terraform.tfvars and state stay out of the check"
  local fmt_files=() f
  while IFS= read -r f; do fmt_files+=("$f"); done < <( (git ls-files; git ls-files --others --exclude-standard) | grep -E '\.(tf|tfvars|tftest\.hcl)$' | sort -u)
  terraform fmt -check -diff "${fmt_files[@]}"
  echo "ok   ${#fmt_files[@]} files formatted"
}

suite_terraform() {
  need terraform
  echo "lock files are gitignored, so each directory starts without one"
  validate_and_test terraform "${tf_dirs[@]}"
  step "replacement order"
  need jq
  tests/replacement-order.sh
  step "destroy order"
  tests/destroy-order.sh
  step "network lock"
  tests/network-lock.sh
}

suite_tflint() {
  need tflint
  step "tflint"
  tflint --init --config "$root/.tflint.hcl" >/dev/null
  local dir
  for dir in "${tf_dirs[@]}"; do
    tflint --chdir="$dir" --config "$root/.tflint.hcl" --format compact
  done
  echo "ok   tflint in ${#tf_dirs[@]} directories"
}

suite_docs() {
  need docker
  step "terraform-docs"
  ./generate-docs.sh --check
}

suite_trivy() {
  need docker
  step "trivy config"
  echo "Terraform only. Accepted findings are in .trivyignore, each with an expiry."
  mkdir -p "$root/.local/trivy-cache"
  docker run --rm -v "$root":/src:ro -v "$root/.local/trivy-cache":/root/.cache/trivy -w /src "$trivy_image" \
    config --quiet --misconfig-scanners terraform --ignorefile .trivyignore --exit-code 1 \
    --skip-dirs .local --skip-dirs '**/.terraform' .
  echo "ok   trivy: no findings outside .trivyignore"
}

suite_links() {
  step "doc links"
  tests/doc-links.sh
}

suite_policies() {
  step "vendored IAM policies"
  need curl
  local policy version
  for policy in modules/aws/modules/addons/policies/aws-load-balancer-controller-v*.json; do
    version="${policy##*-controller-}"
    version="${version%.json}"
    curl -fsSL -o "$work/upstream.json" \
      "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/$version/docs/install/iam_policy.json"
    if ! cmp -s "$policy" "$work/upstream.json"; then
      echo "$policy differs from the aws-load-balancer-controller $version docs/install/iam_policy.json" >&2
      exit 1
    fi
    echo "ok   $policy is the aws-load-balancer-controller $version policy"
  done
}

suite_scripts() {
  step "scripts and workflows"
  need shellcheck
  shellcheck ci/*.sh tests/*.sh ./*.sh
  echo "ok   shellcheck"
  if command -v actionlint >/dev/null; then
    actionlint .github/workflows/*.yml
  else
    need go
    go run "github.com/rhysd/actionlint/cmd/actionlint@$actionlint_version" .github/workflows/*.yml
  fi
  echo "ok   actionlint"
}

for suite in "${suites[@]}"; do
  "suite_$suite"
done

printf '\nall checks passed: %s\n' "${suites[*]}"
