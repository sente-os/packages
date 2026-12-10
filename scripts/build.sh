#!/bin/bash
# Run on Haiku: "tools" builds and installs what Haiku lacks to build our
# apps, OCaml 5.5, dune and opam, unless out/tools has them already; then
# "spotty" builds Spotty.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILT=$HOME/src/build
mkdir -p out/tools out/packages out/release

build() {
	echo "== $1, $(date +%T)"
	bash "packages/$1/build.sh" || { tail -n 60 "$BUILT/$1"/*.log; exit 1; }
}

case $1 in
tools)
	pkgman install -y gcc gcc_syslibs_devel haiku_devel make m4 gzip bzip2 \
		xz_utils patch diffutils unzip pkgconfig devel:libcurl
	for tool in ocaml dune opam; do
		if ! ls out/tools/$tool-*.hpkg > /dev/null 2>&1; then
			build $tool
			cp "$BUILT/out/$tool"-*.hpkg out/tools/
		fi
		pkgman install -y "$PWD"/out/tools/$tool-*.hpkg
	done
	;;
spotty)
	build spotty
	cp "$BUILT/out/spotty"-*.hpkg out/release/
	;;
esac
