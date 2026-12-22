#!/bin/bash
# Keeps Sente's copy of each archive a build is made from, in this
# repository's release "sources", each named by its SHA-256, which
# cross/common.sh's fetch tries before the archive's own server:
#
#   scripts/sources.sh                   what cross/ pins: the toolchain's
#                                        sources, and each target's image and
#                                        packages
#   scripts/sources.sh <file source>...  what those files pin: an app's
#                                        package/source, a port's source
#
# A pin is a line "<url> <sha256>", in cross/sources after the name. One
# kept already is not fetched again; one fetched is checked against its
# SHA-256 before it is kept. Needs GH_TOKEN, which may write releases here.
set -euo pipefail
cd "$(dirname "$0")/.."
repository=sente-os/packages release=sources

pins() {
	if [ $# -eq 0 ]; then
		awk '!/^#/ && NF >= 3 { print $2, $3 }' cross/sources
		for target in cross/targets/*; do
			(
				. "$target"
				echo "$IMAGE"
				[ -z "${OPENGL:-}" ] || echo "$OPENGL"
				[ -z "${EXTRAS:-}" ] || echo "$EXTRAS"
			)
		done
	else
		cat "$@"
	fi | awk 'NF >= 2 && $1 ~ /^https:/ { print $1, $2 }'
}

gh release view $release -R $repository > /dev/null 2>&1 \
	|| gh release create $release -R $repository --prerelease --title "Sources" \
		--notes "Sente's copy of each archive a build is made from, named by its SHA-256." > /dev/null
kept=$(gh release view $release -R $repository --json assets --jq '.assets[].name')
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
pins "$@" | sort -u | while read -r url sum; do
	if grep -qxF "$sum" <<< "$kept"; then continue; fi
	curl -fsSL --retry 5 --retry-all-errors -o "$work/$sum" "$url"
	echo "$sum  $work/$sum" | sha256sum -c --quiet -
	gh release upload $release -R $repository --clobber "$work/$sum"
	rm "$work/$sum"
	echo "kept ${url##*/}"
done
