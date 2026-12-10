#!/bin/bash
# The OCaml libraries our programs are built with (provision/opam), in the
# guest's switch, ~/.opam. Run on the guest before each such build: it does
# nothing once the switch is as provision/opam and opam/ say.
set -euo pipefail
# A Terminal's environment, which ssh's commands lack: opam's builds need
# LIBRARY_PATH, the runtime loader's search path.
set +u; . /boot/system/boot/SetupEnvironment; set -u

REPO=$(cd "$(dirname "$0")/.." && pwd)

want=$(cd "$REPO" && find opam provision/opam -type f | sort | xargs sha256sum | sha256sum)
stamp=$HOME/.opam/sente-libraries
if [ "$(cat "$stamp" 2>/dev/null)" = "$want" ]; then exit; fi

# Our opam repository (opam/) comes first, then open-opam's OCaml
# libraries, then opam's default.
rm -rf "$HOME/opam-haiku" && cp -R "$REPO/opam" "$HOME/opam-haiku"
[ -d "$HOME/.opam" ] || opam init -y -n --disable-sandboxing --compiler=ocaml-system
opam option --global depext=false  # opam cannot install Haiku's packages: ours do
repos=$(opam repo list --short)
echo "$repos" | grep -qx open-opam \
	|| opam repo add -y --rank=1 open-opam git+https://github.com/open-opam/opam-repository.git
echo "$repos" | grep -qx haiku || opam repo add -y --rank=1 haiku "$HOME/opam-haiku"
opam update -y haiku open-opam
opam reinstall -y --pending  # what a changed patch in opam/ rebuilds
opam install -y $(grep -v -e '^#' -e '^$' "$REPO/provision/opam")
echo "$want" > "$stamp"
