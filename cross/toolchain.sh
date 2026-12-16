#!/bin/bash
# The toolchain for a target, which cross/run.sh makes, kept in
# sente-os/packages' release "toolchain": cross/toolchain.sh get|put TARGET.
#
# Its name ends in a hash of all it is made from, so a change here never meets
# a toolchain made without it: get fetches the one this copy of the repository
# asks for, or makes it, from the last one kept, whose steps that did not change
# are not run again; put keeps it, if it is not kept already.
set -euo pipefail
cd "$(dirname "$0")/.."
command=$1 target=$2
repository=sente-os/packages release=toolchain
. "cross/targets/$target"
key=$({ find cross patches/ocaml-* opam/packages -type f \
	! -path 'cross/targets/*' ! -name app.sh ! -name index.sh; echo "cross/targets/$target"; } \
	| LC_ALL=C sort | xargs sha256sum | sha256sum | cut -c1-12)
asset=toolchain-$target-$key.tar.zst

kept() { # the names of those kept, the last made first
	gh release view $release -R $repository --json assets \
		--jq '.assets | sort_by(.createdAt) | reverse | .[].name' \
		| { grep "^toolchain-$target-" || true; }
}
fetch() { # <name>: unpacked, with the container it was made in
	gh release download $release -R $repository -p "$1" -D out --clobber
	mkdir -p out/cross && tar --zstd -xf "out/$1" -C out/cross && rm "out/$1"
	[ ! -f out/cross/image.tar ] || docker load -q -i out/cross/image.tar
}

case $command in
get)
	all=$(kept)
	if grep -qxF "$asset" <<< "$all"; then
		fetch "$asset"
	else
		echo "$asset is not kept: making it"
		[ -z "$all" ] || fetch "$(head -1 <<< "$all")"
		bash cross/run.sh "$target"
	fi ;;
put)
	if grep -qxF "$asset" <<< "$(kept)"; then
		echo "$asset is kept already"
		exit
	fi
	. cross/image.sh
	docker save -o out/cross/image.tar "$image"
	# package checks a licence's name against those of Haiku's source.
	sudo tar --zstd -cf "out/$asset" -C out/cross work/container \
		"work/gcc/$ARCH" work/haiku work/source/haiku/data/system/data/licenses work/ocaml work/libraries \
		"$target" image.tar
	gh release upload $release -R $repository "out/$asset"
	# The one before stays, for builds that began with it.
	kept | tail -n +3 \
		| while read -r old; do gh release delete-asset $release "$old" -R $repository -y; done ;;
esac
