#!/bin/bash
# Builds Spotty on Haiku; or, given "tools", what Haiku lacks to build it:
# OCaml 5.5, dune and opam, unless out/tools has them already.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILT=$HOME/src/build
mkdir -p out/tools out/packages

build() {
	echo "== $1, $(date +%T)"
	bash "packages/$1/build.sh" || { tail -n 60 "$BUILT/$1"/*.log; exit 1; }
}

pkgman install -y gcc gcc_syslibs_devel haiku_devel make m4 gzip bzip2 \
	xz_utils patch diffutils unzip pkgconfig devel:libcurl
for tool in ocaml dune opam; do
	if ! ls out/tools/$tool-*.hpkg > /dev/null 2>&1; then
		build $tool
		cp "$BUILT/out/$tool"-*.hpkg out/tools/
	fi
	pkgman install -y "$PWD"/out/tools/$tool-*.hpkg
done
[ "${1:-}" != tools ] || exit 0
build spotty
mkdir -p out/release && cp "$BUILT/out/spotty"-*.hpkg out/release/
