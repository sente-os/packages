#!/bin/bash
# Lays out the store's two repositories in out/store, of the packages just
# built, in out/built/<target>. A package published already stays as it is:
# a computer that has it would not take another of its version.
set -euo pipefail
cd "$(dirname "$0")/.."
site=https://pkg.getsente.io

repository() { # TARGET ARTIFACT
	local target=$1 to=out/store/$1
	mkdir -p "$to/packages"
	for package in out/built/"$2"/*.hpkg; do
		name=${package##*/}
		case $name in *-"${target##*/}".hpkg) ;; *) echo "$name is not for $target"; exit 1 ;; esac
		status=$(curl -sL -o "$to/packages/$name" -w '%{http_code}' "$site/$target/packages/$name")
		case $status in
		200) echo "$target: $name, as published" ;;
		404) cp "$package" "$to/packages/$name"; echo "$target: $name, new" ;;
		*) echo "$site answered $status for $name"; exit 1 ;;
		esac
	done
	sed -e "s|@TARGET@|$target|g" -e "s|@ARCH@|${target##*/}|g" store/repo.info > "$to/repo.info"
}

rm -rf out/store
repository haiku/x86_64 packages-haiku-amd64
repository airos/arm64 packages-airos-arm64
cp store/index.html out/store/
