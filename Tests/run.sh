#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
swiftc Sources/{Models,T3Refresh,UsageStore,AgyUsageFallback}.swift Tests/Accounts.swift -o "$tmp/accounts"
"$tmp/accounts"
