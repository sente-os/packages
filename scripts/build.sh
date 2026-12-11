#!/bin/bash
# Run on Haiku, after scripts/prepare.sh: installs what Haiku lacks to build
# our apps, OCaml 5.5, dune and opam (out/tools), the libraries they use
# (out/libraries) and others' packages they require (ports), building what is
# not there yet; then builds and tries the app to be built, if there is one.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILT=$HOME/src/build
mkdir -p out/tools out/libraries out/packages out/release

pkgman install -y gcc gcc_syslibs_devel haiku_devel make m4 gzip bzip2 \
	xz_utils patch diffutils unzip pkgconfig devel:libcurl openssl3_devel
for tool in ocaml dune opam; do
	if ! ls out/tools/$tool-*.hpkg > /dev/null 2>&1; then
		echo "== $tool, $(date +%T)"
		bash packages/$tool/build.sh || { tail -n 60 "$BUILT/$tool"/*.log; exit 1; }
		cp "$BUILT/out/$tool"-*.hpkg out/tools/
	fi
	pkgman install -y "$PWD"/out/tools/$tool-*.hpkg
done

echo "== libraries, $(date +%T)"
stamp=$HOME/.opam/sente-libraries
[ ! -f out/libraries/opam.tar.gz ] || tar -xzf out/libraries/opam.tar.gz -C "$HOME"
before=$(cat "$stamp" 2>/dev/null || true)
bash provision/opam.sh
[ "$(cat "$stamp")" = "$before" ] \
	|| tar -czf out/libraries/opam.tar.gz -C "$HOME" --exclude=.opam/download-cache .opam opam-haiku

bash scripts/ports.sh
for app in $(cat apps); do
	echo "== $app, $(date +%T)"
	bash scripts/app.sh "$app"
done
