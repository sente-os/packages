#!/bin/bash
# Runs steps for a target on Linux, in a container: cross/run.sh TARGET STEP...,
# a step one of this folder's scripts, or an app's name, whose source is
# src/APP. With no step, the toolchain's, in order. What they make is in
# out/cross: work/, the toolchain, and TARGET/, with packages/ in it.
set -euo pipefail
cd "$(dirname "$0")/.."
target=$1
shift
[ $# -gt 0 ] || set -- gcc haiku-tools sysroot pdfhummus gmp ocaml libraries
engine=$(command -v docker || command -v podman)
mkdir -p out/cross/work "out/cross/$target"
work=${CROSS_WORK:-$PWD/out/cross/work}  # a volume's name, on a Mac
. cross/image.sh
$engine image inspect "$image" > /dev/null 2>&1 \
	|| $engine build -q -t "$image" - < cross/Containerfile > /dev/null
for step in "$@"; do
	[ -f "cross/$step.sh" ] && command=("/repo/cross/$step.sh") || command=(/repo/cross/app.sh "$step")
	$engine run --rm -e TARGET="$target" -v "$PWD:/repo:ro" -v "$work:/work" \
		-v "$PWD/out/cross/$target:/out" "$image" bash "${command[@]}"
done
