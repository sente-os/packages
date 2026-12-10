#!/bin/bash
# The compiler targets plain ARMv8.0 (no -march), so the package and the
# programs it builds run on the Raspberry Pi 4 as well as under QEMU.
NAME=ocaml VERSION=5.5.2 REVISION=3
SUMMARY="The OCaml compiler, with native code"
DESCRIPTION="OCaml $VERSION: the bytecode and native-code compilers, the toplevel, \
the runtime and the standard library, with native dynamic linking. Patched for \
Haiku's native backends (patches/ocaml-$VERSION-haiku-native.patch)."
LICENSE="GNU LGPL v2.1"
COPYRIGHT="1996-2026 Institut National de Recherche en Informatique et en Automatique"
HOMEPAGE="https://ocaml.org"
. "$(dirname "$0")/../lib.sh"

# In a Git checkout, git apply skips every file of a patch and says nothing,
# unless it cannot see the checkout.
GIT_CEILING_DIRECTORIES=$REPO/src git apply "$REPO/patches/ocaml-$VERSION-haiku-native.patch"
./configure --prefix=$PREFIX --mandir=$PREFIX/documentation/man \
	--docdir=$PREFIX/documentation/packages/ocaml > "$WORK/configure.log"
make -j"$JOBS" > "$WORK/build.log"
make install DESTDIR="$STAGE" > "$WORK/install.log"
[ -x "$STAGE$PREFIX/bin/ocamlopt" ]  # native code, which the patch brings

# ocamlopt assembles and links with gcc and binutils.
create_package haiku_devel gcc_syslibs_devel cmd:gcc cmd:as cmd:ld
