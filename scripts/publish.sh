#!/bin/bash
# Publishes an app's last release: opens the pull request that has the
# registry name it, which merges once its checks pass. Run on your own
# machine: scripts/publish.sh cally
set -euo pipefail
app=$1
repository=sente-os/packages
release=$(gh api "repos/sente-os/$app/releases/latest")
version=$(jq -r .tag_name <<< "$release")
lines() { # TARGET: each package of the release for it
	jq -er --arg arch "-${1##*/}.hpkg" --arg target "$1" \
		'[.assets[] | select(.name | endswith($arch))] | if length == 0 then error("none") else .[] end
		| "\($target) \(.browser_download_url) \(.digest | ltrimstr("sha256:"))"' <<< "$release"
}
folder=$(mktemp -d)
trap 'rm -rf "$folder"' EXIT
git clone -q --depth 1 "git@github.com:$repository.git" "$folder"
cd "$folder"
branch=publish-$app-$version
git switch -q -c "$branch"
mkdir -p registry
{ echo "# $(gh api "repos/sente-os/$app" --jq .description)"; lines haiku/x86_64; lines airos/arm64; } > "registry/$app"
git add registry
title="Publish $app $version"
git commit -qm "$title"
git push -q origin "$branch"
gh pr create -R $repository --base main --head "$branch" --title "$title" \
	--body "https://github.com/sente-os/$app/releases/tag/$version"
gh pr merge "$branch" -R $repository --squash --auto
