#!/bin/bash
# The tag of the release an app's recipe asks for, in the app's repository,
# the current folder: scripts/tag.sh APP [PORT]. It is the recipe's version,
# with our revision too for another's app, and for a PORT of its
# package/ports, whose name begins it. Fails, before anything is built, when
# that tag is released already, when CHANGES.md has no entry for it
# (notes.sh), or when the registry here has no <name>.toml, which the store
# refuses a package without. Needs GH_TOKEN, which may read the app's releases.
set -euo pipefail
app=$1 port=${2:-}
here=$(dirname "$0")/..
recipe=package/${port:+ports/$port/}build.sh
eval "$(grep -m1 '^NAME=' "$recipe")"
tag=${port:+$port-}$VERSION
if [ -n "$port" ] || [ -f package/source ]; then tag+=-$REVISION; fi
if gh release view "$tag" -R "sente-os/$app" > /dev/null 2>&1; then
	echo "$tag is released already: set the next in $recipe" >&2
	exit 1
fi
bash "$here/scripts/notes.sh" "$app" "$tag" "$port" > /dev/null
if [ ! -f "$here/registry/$NAME/$NAME.toml" ]; then
	echo "sente-os/packages has no registry/$NAME/$NAME.toml: add it there first" >&2
	exit 1
fi
echo "$tag"
