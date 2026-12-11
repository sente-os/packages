#!/bin/bash
# Run on Haiku: "tools" builds and installs what Haiku lacks to build our
# apps, OCaml 5.5, dune and opam, unless out/tools has them already; then
# "libraries" the OCaml libraries they use, kept in out/libraries, and
# "apps" the apps.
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
	stamp=$HOME/.opam/sente-libraries
	[ ! -f out/libraries/opam.tar.gz ] || tar -xzf out/libraries/opam.tar.gz -C "$HOME"
	before=$(cat "$stamp" 2>/dev/null || true)
	bash provision/opam.sh
	[ "$(cat "$stamp")" = "$before" ] \
		|| tar -czf out/libraries/opam.tar.gz -C "$HOME" --exclude=.opam/download-cache .opam opam-haiku
	;;
apps)
	# PDF-Writer, which Markdown needs: the one in the store, or a new one.
	pdfhummus=pdfhummus-4.9.2-1-$(getarch).hpkg
	if ! curl -fsSL -o "out/release/$pdfhummus" "https://pkg.getsente.io/haiku/$(getarch)/packages/$pdfhummus"; then
		rm -f "out/release/$pdfhummus"
		pkgman install -y cmake
		build pdfhummus
		cp "$BUILT/out/$pdfhummus" out/release/
	fi
	pkgman install -y "$PWD/out/release/$pdfhummus"
	for app in $(grep -v '^#' apps | cut -d' ' -f1); do
		build "$app"
		cp "$BUILT/out/$app"-*.hpkg out/release/
		pkgman install -y "$PWD"/out/release/$app-*.hpkg
	done
	bash scripts/try.sh
	;;
esac
