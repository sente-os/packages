#!/bin/bash
# The notes of an app's release, for its page on GitHub, from the app's
# CHANGES.md in the current folder: scripts/notes.sh APP VERSION [PORT]. Its entry
# for VERSION, a sentence saying what the release is, then ### New, ### Fixed
# or ### Upgrading, each paragraph and item joined into one line, as GitHub
# keeps every line break; then what the app is and how to install it. Fails
# when CHANGES.md has no entry for VERSION. With a PORT, of the app's
# package/ports, what its recipe says of it, and how to install it.
set -euo pipefail
app=$1 version=$2 port=${3:-}
if [ -z "$port" ]; then
entry=$(awk -v head="## $version (" '
	/^## / { on = index($0, head) == 1; next }
	on' CHANGES.md 2> /dev/null | sed '/./,$!d')
if [ -z "$entry" ]; then
	echo "CHANGES.md has no entry for $version: ## $version (YYYY-MM-DD)" >&2
	exit 1
fi
# A line that begins nothing new goes on the one before it.
awk '
	/^[[:space:]]*$/ { if (line != "") print line; line = ""; print ""; next }
	/^[[:space:]]*(- |#)/ || line == "" { if (line != "") print line; line = $0; next }
	{ sub(/^[[:space:]]+/, ""); line = line " " $0 }
	END { if (line != "") print line }' <<< "$entry" | cat -s
echo
echo "$(gh api "repos/sente-os/$app" --jq .description)."
else
	# The recipe's own words, read without building it.
	eval "$(sed '/lib\.sh"$/,$d' "package/ports/$port/build.sh")"
	printf '%s\n\n%s\n\n%s\n' "$SUMMARY" "$DESCRIPTION" "$HOMEPAGE"
fi
cat <<N

Install it in Terminal: add Sente's packages once, on Haiku (64-bit Intel or AMD)

    pkgman add-repo https://pkg.getsente.io/haiku/x86_64

or on air/OS (64-bit ARM)

    pkgman add-repo https://pkg.getsente.io/airos/arm64

then

    pkgman install ${port:-$app}
N
