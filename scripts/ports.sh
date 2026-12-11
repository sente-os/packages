#!/bin/bash
# Run on Haiku: puts each port (ports) in out/release, the one published or
# else a new one, and installs it. The argument is the repository it is for,
# such as haiku/x86_64.
set -euo pipefail
cd "$(dirname "$0")/.."
BUILT=$HOME/src/build
mkdir -p out/release
for port in $(grep -v '^#' ports); do
	eval "$(grep '^NAME=' "packages/$port/build.sh")"
	package=$NAME-$VERSION-$REVISION-$(getarch).hpkg
	if [ ! -f "out/release/$package" ] \
		&& ! curl -fsSL -o "out/release/$package" "https://pkg.getsente.io/$1/packages/$package"; then
		rm -f "out/release/$package"
		echo "== $port, $(date +%T)"
		for needs in "packages/$port/needs" "packages/$port/needs-$(getarch)"; do
			if [ -f "$needs" ]; then pkgman install -y $(cat "$needs"); fi
		done
		bash "packages/$port/build.sh" || { tail -n 60 "$BUILT/$port"/*.log; exit 1; }
		cp "$BUILT/out/$package" out/release/
	fi
	# One installed already keeps its file's name there, and pkgman fails on it.
	[ -e "/boot/system/packages/$package" ] || pkgman install -y "$PWD/out/release/$package"
done
