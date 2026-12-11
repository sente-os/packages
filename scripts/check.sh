#!/bin/bash
# Says what publishing the apps would forget: a package that one requires or is
# built with and nothing here builds, or an app the store's page leaves out.
# Run once the apps are fetched, before anything is built.
set -euo pipefail
cd "$(dirname "$0")/.."
list() { grep -v '^#' "$1" | cut -d' ' -f1; }
ours=" $(list apps | tr '\n' ' ') $(list ports | tr '\n' ' ') "
forgotten=0
forget() { echo "forgotten: $*" >&2; forgotten=1; }

for name in $ours; do
	recipe=packages/$name/build.sh
	[ -f "$recipe" ] || { forget "$name has no recipe, $recipe"; continue; }
	# What its package requires: the system has the lib: and cmd: ones.
	for required in $(sed -n 's/^create_package//p' "$recipe" | sed 's/#.*//' \
		| grep -oE '"[^"]*"|[^ ]+' | tr -d '"' | cut -d' ' -f1 | grep -v :); do
		case $ours in *" $required "*) ;; *) forget "$name requires $required, which is in neither apps nor ports" ;; esac
	done
done
for name in $(list ports); do
	[ -f "packages/$name/source" ] || forget "$name names no source"
done
for app in $(list apps); do
	grep -qE "pkgman install $app(<|\$)" store/index.html \
		|| forget "$app is not in store/index.html"
done
[ $forgotten = 0 ] && echo "nothing is forgotten"
