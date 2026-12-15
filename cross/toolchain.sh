#!/bin/bash
# The toolchain for a target, which cross/run.sh makes, kept in
# sente-os/packages' release "toolchain": cross/toolchain.sh get|put TARGET.
#
# Its name ends in a hash of all it is made from, so a change here never meets
# a toolchain made without it: get fetches the one this copy of the repository
# asks for, or makes it, and put keeps it, if it is not kept already.
set -euo pipefail
cd "$(dirname "$0")/.."
command=$1 target=$2
repository=sente-os/packages release=toolchain
. "cross/targets/$target"
key=$({ find cross patches/ocaml-* opam/packages -type f \
	! -path 'cross/targets/*' ! -name app.sh ! -name index.sh; echo "cross/targets/$target"; } \
	| LC_ALL=C sort | xargs sha256sum | sha256sum | cut -c1-12)
asset=toolchain-$target-$key.tar.zst

case $command in
get)
	if gh release download $release -R $repository -p "$asset" -D out --clobber 2> /dev/null; then
		mkdir -p out/cross && tar --zstd -xf "out/$asset" -C out/cross && rm "out/$asset"
		echo "fetched $asset"
	else
		echo "$asset is not kept: making it"
		bash cross/run.sh "$target"
	fi ;;
put)
	if gh release view $release -R $repository --json assets --jq '.assets[].name' | grep -qxF "$asset"; then
		echo "$asset is kept already"
		exit
	fi
	# package checks a licence's name against those of Haiku's source.
	sudo tar --zstd -cf "out/$asset" -C out/cross "work/gcc/$ARCH" work/haiku \
		work/source/haiku/data/system/data/licenses work/ocaml work/libraries "$target"
	gh release upload $release -R $repository "out/$asset"
	# The one before stays, for builds that began with it.
	gh release view $release -R $repository --json assets \
		--jq '.assets | sort_by(.createdAt) | reverse | .[].name' \
		| { grep "^toolchain-$target-" || true; } | tail -n +3 \
		| while read -r old; do gh release delete-asset $release "$old" -R $repository -y; done ;;
esac
