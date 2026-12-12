#!/bin/bash
# In Haiku: what pkgman reads of each repository in the host's out/store, and
# that what Haiku's holds installs.
set -eo pipefail
. vm/common.sh
set -u
for file in $(curl -fsS $host/out/store.list); do
	mkdir -p "out/$(dirname "$file")"
	fetch "$file" "out/$file"
done
cd out/store
for repository in haiku/x86_64 airos/arm64; do
	ls $repository/packages/*.hpkg > /dev/null 2>&1 || continue
	(cd $repository
	package_repo create -q repo.info packages/*.hpkg
	package_repo list repo
	put repo "result/$(tr / - <<< $repository).repo")
done
if ls haiku/x86_64/packages/*.hpkg > /dev/null 2>&1; then
	install "$PWD"/haiku/x86_64/packages/*.hpkg
fi
