#!/usr/bin/env bash
# Runs the node template's offline tests with Terraform mock providers. No AWS access needed.
#
# The Platform writes its own __vcluster__variables.tf next to the template when it runs it,
# so the fixture that stands in for it cannot live in node/. This script copies node/ into a
# temporary directory, adds the fixture and the tests, and runs them there.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

cp "$here"/../node/*.tf "$work"/
cp -R "$here"/../node/validation "$work"/validation
cp "$here"/fixture/__vcluster__variables.tf "$work"/
mkdir "$work/tests"
cp "$here"/zone.tftest.hcl "$work/tests/"

cd "$work"
terraform init -backend=false -input=false >/dev/null
terraform test "$@"
