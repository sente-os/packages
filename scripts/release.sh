#!/bin/bash
# Releases an app in its repository, the current folder, at the commit checked
# out there: scripts/release.sh APP TAG BUILT [PORT]. BUILT has a folder for
# each target, with the package build.yml built for it. The release is tagged
# TAG, has the packages, and has for its notes what notes.sh writes. With a
# PORT, of the app's package/ports, the release is that port's. Needs
# GH_TOKEN, which may write the app's releases.
set -euo pipefail
app=$1 tag=$2 built=$3 port=${4:-}
here=$(dirname "$0")/..
eval "$(grep -m1 '^NAME=' "package/${port:+ports/$port/}build.sh")"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# Two systems may be of one architecture, so here a package is named for its
# target; in a system's own repository, as pkgman has it.
targets=$(bash "$here/scripts/targets.sh")
while IFS=$'\t' read -r target _ arch _; do
	cp "$built/$target/$NAME-$VERSION-$REVISION-$arch.hpkg" \
		"$work/$NAME-$VERSION-$REVISION-$target.hpkg"
done <<< "$targets"
bash "$here/scripts/notes.sh" "$app" "$tag" "$port" > "$work/notes.md"
# The newest release a visitor is shown is the app's, never a port's.
gh release create "$tag" -R "sente-os/$app" --target "$(git rev-parse HEAD)" --title "$tag" \
	${port:+--latest=false} --notes-file "$work/notes.md" "$work"/*.hpkg
