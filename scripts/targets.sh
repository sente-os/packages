#!/bin/bash
# The systems packages are built for, as cross/targets/ names them, which is all
# that knows them: a line for each, its target, its repository at
# pkg.getsente.io, its architecture and what a person calls it, apart by tabs.
set -euo pipefail
cd "$(dirname "$0")/../cross/targets"
for target in *; do (
	. "./$target"
	printf '%s\t%s\t%s\t%s\n' "$target" "${target/-//}" "$ARCH" "$SYSTEM"
) done
