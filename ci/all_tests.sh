#!/usr/bin/env bash
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root_dir"

echo "roc $(roc version)"

echo ""
echo "Checking format..."
roc fmt --check main.roc BitbucketConfig.roc BitbucketClient.roc BitbucketRequest.roc examples

echo ""
echo "Checking package..."
roc check main.roc

echo ""
echo "Running package tests..."
roc test main.roc
