#!/bin/bash
NAME=dune VERSION=3.25.0 REVISION=3
SUMMARY="dune, the OCaml build system"
DESCRIPTION="Builds OCaml projects: libraries, executables and tests, from dune files."
LICENSE="MIT" COPYRIGHT="2016-2026 Jane Street Group, LLC"
HOMEPAGE="https://dune.build"
. "$(dirname "$0")/../lib.sh"

# Bootstraps itself with the ocaml toplevel, then builds its release.
make release > "$WORK/build.log" 2>&1
./_boot/dune.exe install --prefix $PREFIX --destdir "$STAGE" \
	--mandir $PREFIX/documentation/man --docdir $PREFIX/documentation/packages \
	dune > "$WORK/install.log" 2>&1
create_package ocaml
