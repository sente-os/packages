#!/bin/bash
# On the CI's machine, before vm/run.sh TARGET app APP: the app's recipe and
# its ports' in packages/, each port's source unless its package is in
# out/result already, from its last release.
set -euo pipefail
cd "$(dirname "$0")/.."
target=$1 app=$2 arch=${1##*-}
mkdir -p out/result
cp -R "src/$app/package" "packages/$app"
for recipe in src/$app/package/ports/*/; do
	[ -d "$recipe" ] || continue
	name=$(basename "$recipe")
	cp -R "$recipe" "packages/$name"
	eval "$(grep '^NAME=' "$recipe/build.sh")"
	[ -f "out/result/$NAME-$VERSION-$REVISION-$arch.hpkg" ] || bash scripts/fetch.sh "$name"
done
