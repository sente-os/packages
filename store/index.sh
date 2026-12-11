#!/bin/bash
# In Haiku's VM: what pkgman reads of each repository in out/store, and that
# what Haiku's holds installs.
set -euo pipefail
cd "$(dirname "$0")/../out/store"
for repository in haiku/x86_64 airos/arm64; do
	ls $repository/packages/*.hpkg > /dev/null 2>&1 || continue
	(cd $repository
	package_repo create -q repo.info packages/*.hpkg
	sha256sum repo | cut -d' ' -f1 > repo.sha256
	package_repo list repo)
done
if ls haiku/x86_64/packages/*.hpkg > /dev/null 2>&1; then
	pkgman install -y "$PWD"/haiku/x86_64/packages/*.hpkg
fi
