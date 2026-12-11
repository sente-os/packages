#!/bin/bash
# Run on Haiku: "tools" builds and installs what Haiku lacks to build our
# apps, OCaml 5.5, dune and opam, unless out/tools has them already; then
# "libraries" the OCaml libraries they use, kept in out/libraries, and
# "spotty" Spotty.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILT=$HOME/src/build
mkdir -p out/tools out/libraries out/packages out/release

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
libraries)
	[ ! -f out/libraries/opam.tar.gz ] || tar -xzf out/libraries/opam.tar.gz -C "$HOME"
	bash provision/opam.sh
	[ -f out/libraries/opam.tar.gz ] \
		|| tar -czf out/libraries/opam.tar.gz -C "$HOME" --exclude=.opam/download-cache .opam opam-haiku
	;;
spotty)
	build spotty
	cp "$BUILT/out/spotty"-*.hpkg out/release/
	# The C++ library it asks for: an older system's lacks a newer version.
	pkgman install -y "$PWD"/out/release/spotty-*.hpkg
	for f in /boot/system/apps/Spotty /boot/system/add-ons/input_server/filters/spotty; do
		echo "$f"; objdump -p "$f" | grep -E 'NEEDED|GLIBCXX|CXXABI|GCC_' || true
	done
	;;
esac
