default:
    @just --list

# Every offline check, or the named suites: just check fmt tflint. See ci/check.sh --help
check *SUITES:
    ci/check.sh {{ SUITES }}

# Format every Terraform file
fmt:
    terraform fmt -recursive

# Write each module's inputs, outputs and resources into its README
docs:
    ./generate-docs.sh
