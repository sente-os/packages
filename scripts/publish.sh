#!/bin/bash
# Publishes an app's release, its last if no VERSION is given: opens the pull
# request that has the registry name it, which merges once its checks pass.
# A release runs it (release.yml), with the token of the App sente-registry;
# run on your own machine, it is yours: scripts/publish.sh cally [TAG]. With a
# PORT, the release of TAG is that port's, which the app installs.
set -euo pipefail
app=$1 version=${2:-} port=${3:-}
listing=registry/$app
if [ -n "$port" ]; then file=registry/ports/$port; else file=$listing/release; fi
repository=sente-os/packages
release=$(gh api "repos/sente-os/$app/releases/${version:+tags/}${version:-latest}")
version=$(jq -r .tag_name <<< "$release")
lines() { # TARGET REPOSITORY: each package of the release for it
	jq -er --arg target "-$1.hpkg" --arg repository "$2" \
		'[.assets[] | select(.name | endswith($target))] | if length == 0 then error("none") else .[] end
		| "\($repository) \(.browser_download_url) \(.digest | ltrimstr("sha256:"))"' <<< "$release"
}
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
if [ -n "${GH_TOKEN:-}" ]; then
	url="https://x-access-token:$GH_TOKEN@github.com/$repository.git"
else
	url="git@github.com:$repository.git"
fi
git clone -q --depth 1 "$url" "$folder"
cd "$folder"
branch=publish-$app-$version
git switch -q -c "$branch"
mkdir -p "$(dirname "$file")"
if [ -z "$port" ]; then about=$(gh api "repos/sente-os/$app" --jq .description); else about=$(jq -r .body <<< "$release" | head -1 | tr -d '\r'); fi
echo "# $about" > "$file"
bash scripts/targets.sh > "$folder/.git/targets"
while IFS=$'\t' read -r target folder_of _; do lines "$target" "$folder_of" >> "$file"; done < "$folder/.git/targets"
if [ -z "$port" ]; then # what the store shows of it, but its screenshots, which are kept here
	of() { gh api -H "Accept: application/vnd.github.raw" "repos/sente-os/$app/contents/package/$1?ref=$version"; }
	of build.sh | python3 store/depot.py words "$app" > "$listing/app.json"
	has=$(gh api "repos/sente-os/$app/git/trees/$version?recursive=1" --jq '.tree[].path')
	if grep -qx package/pictures/icon.hvif <<< "$has"; then of pictures/icon.hvif > "$listing/icon.hvif"; fi
fi
git add registry
if git diff --cached --quiet; then
	echo "$app $version is published already"
	exit 0
fi
title="Publish $version"
[ -n "$port" ] || title="Publish $app $version"
git commit -qm "$title"
git push -q --force origin "$branch"
if [ -z "$(gh pr list -R $repository --head "$branch" --state open --json number --jq '.[].number')" ]; then
	gh pr create -R $repository --base main --head "$branch" --title "$title" \
		--body "https://github.com/sente-os/$app/releases/tag/$version"
fi
gh pr merge "$branch" -R $repository --squash --auto
