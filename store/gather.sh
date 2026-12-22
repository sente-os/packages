#!/bin/bash
# Lays out the store's two repositories in out/store, of the packages the
# registry names: a file registry/<name>/release a package's release, which
# begins with "#" and what it is, for the store's page, and has a line for each
# of its packages, with the repository it is for, its URL and its SHA-256.
# Beside the repositories goes what the store shows of each package, its page
# and what Bento and Games show (metadata.py).
set -euo pipefail
cd "$(dirname "$0")/.."
targets=$(bash scripts/targets.sh | cut -f2 | paste -sd' ' -)
rm -rf out/store
for target in $targets; do
	mkdir -p "out/store/$target/packages"
	sed -e "s|@TARGET@|$target|g" -e "s|@ARCH@|${target##*/}|g" store/repo.info > "out/store/$target/repo.info"
done

shopt -s nullglob
for file in registry/*/release; do
	name=$(basename "${file%/release}")
	while read -r target url sum; do
		case $target in \#) continue ;; esac
		case " $targets " in *" $target "*) ;; *) echo "$file: no repository $target" >&2; exit 1 ;; esac
		case $url in https://github.com/sente-os/*/releases/download/*/"$name"-[0-9]*-"${target/\//-}".hpkg) ;;
			*) echo "$file: $url is not of a release of $name, for $target" >&2; exit 1 ;; esac
		# pkgman knows a package by its architecture, and its release by its target.
		package=${url##*/} package=${package%-"${target/\//-}".hpkg}-${target##*/}.hpkg
		curl -fsSL --retry 5 --retry-all-errors -o "out/store/$target/packages/$package" "$url"
		echo "$sum  out/store/$target/packages/$package" | sha256sum -c --quiet
		echo "$target: $package"
	done < "$file"
done
python3 store/metadata.py registry out/store
