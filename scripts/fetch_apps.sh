#!/bin/bash
# Fetches each app (apps) into src/, and its package's files into packages/.
set -euo pipefail
cd "$(dirname "$0")/.."
grep -v '^#' apps | while read -r package repository commit; do
	git init -q "src/$package"
	git -C "src/$package" fetch -q --depth 1 "https://github.com/sente-os/$repository.git" "$commit"
	git -C "src/$package" -c advice.detachedHead=false checkout -q FETCH_HEAD
	rm -rf "src/$package/.git"
	cp -R "src/$package/package" "packages/$package"
done
