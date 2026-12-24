#!/bin/bash
# Indexes each repository store/gather.sh laid out in out/store that has a
# package, with Haiku's own tools (cross/index.sh): its repo, which pkgman
# reads, and that file's SHA-256 beside it. Needs a toolchain, any target's,
# for Haiku's tools: cross/toolchain.sh get.
set -euo pipefail
cd "$(dirname "$0")/.."
shopt -s nullglob
targets=$(bash scripts/targets.sh)
while IFS=$'\t' read -r target folder _ <&3; do
	repository=out/store/$folder
	packages=("$repository"/packages/*.hpkg)
	[ ${#packages[@]} -gt 0 ] || continue
	bash cross/run.sh "$target" index
	cp "out/cross/$target/repo" "$repository/repo"
	sha256sum "$repository/repo" | cut -d' ' -f1 > "$repository/repo.sha256"
done 3<<< "$targets"
