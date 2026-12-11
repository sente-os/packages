#!/bin/bash
# Run on the CI's machine, before what it is to build: TARGET is haiku-x86_64
# or airos-arm64, and APP one fetched into src/, or none. What is built with
# is the toolchain last kept; if FRESH, only its programs for air/OS, which are
# built elsewhere.
set -euo pipefail
cd "$(dirname "$0")/.."
target=$1 app=$2
mkdir -p out
if { [ "${FRESH:-}" != true ] || [ "$target" = airos-arm64 ]; } && gh release download toolchain -R sente-os/packages \
	-p "$target.tar" -O out/toolchain.tar; then
	tar -xf out/toolchain.tar -C out
	rm out/toolchain.tar
	[ "${FRESH:-}" != true ] || rm -rf out/libraries out/release
elif [ -n "$app" ] || [ "$target" = airos-arm64 ]; then
	echo "no toolchain for $target: run toolchain.yml in sente-os/packages" >&2
	exit 1
fi
: > apps
if [ -n "$app" ]; then
	echo "$app" > apps
	cp -R "src/$app/package" "packages/$app"
else
	bash scripts/fetch.sh $(grep -v '^#' ports)
	[ "$target" = airos-arm64 ] || bash scripts/fetch.sh ocaml dune opam
fi
