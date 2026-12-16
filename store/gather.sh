#!/bin/bash
# Lays out the store's two repositories in out/store, of the packages the
# registry names: a file registry/<app>/release an app, which begins with "#"
# and what it is, for the store's page, and has a line for each package of its
# release, with the repository it is for, its URL and its SHA-256. One in
# registry/ports/ is a port an app releases and installs, which the page leaves
# out. Beside the repositories goes what Bento shows of each app (depot.py).
set -euo pipefail
cd "$(dirname "$0")/.."
targets="haiku/x86_64 airos/arm64"
rm -rf out/store
for target in $targets; do
	mkdir -p "out/store/$target/packages"
	sed -e "s|@TARGET@|$target|g" -e "s|@ARCH@|${target##*/}|g" store/repo.info > "out/store/$target/repo.info"
done

apps='' install=''
shopt -s nullglob
for file in registry/*/release registry/ports/*; do
	[ -f "$file" ] || continue
	case $file in
	registry/ports/*) name=${file##*/} from='*' ;;
	*) name=$(basename "${file%/release}") from=$name ;;
	esac
	while read -r target url sum; do
		case $target in \#) [ "$from" = "$name" ] || continue
			apps+="<li><a href=\"https://github.com/sente-os/$name\">${name^}</a>: $url $sum</li>"$'\n'
			install+="pkgman install $name"$'\n'; continue ;; esac
		package=${url##*/}
		case " $targets " in *" $target "*) ;; *) echo "$file: no repository $target" >&2; exit 1 ;; esac
		case $url in https://github.com/sente-os/$from/releases/download/*/"$name"-[0-9]*-"${target##*/}".hpkg) ;;
			*) echo "$file: $url is not of $name's releases, for $target" >&2; exit 1 ;; esac
		curl -fsSL -o "out/store/$target/packages/$package" "$url"
		echo "$sum  out/store/$target/packages/$package" | sha256sum -c --quiet
		echo "$target: $package"
	done < "$file"
done
python3 store/depot.py lay-out registry out/store store/repo.info
page=$(cat store/index.html)
page=${page/@APPS@/"${apps%$'\n'}"}
page=${page/@INSTALL@/"${install%$'\n'}"}
printf '%s\n' "$page" > out/store/index.html
