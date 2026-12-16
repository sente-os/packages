#!/bin/bash
# GMP, a static library zarith links into itself, as /out/gmp.tar, which
# use_sysroot lays over the target's own: air/OS has no package of it.
. /repo/cross/common.sh
use_sysroot
S=$(mktemp -d) D=$(mktemp -d)
tar -xf "$(source_of gmp)" -C "$S" --strip-components 1
cd "$S"
stamp gmp
{
	./configure --host="$TRIPLE" --disable-shared --with-pic \
		CC="$TRIPLE-gcc --sysroot=/sysroot" CC_FOR_BUILD=gcc
	make -j"$JOBS"
} > log 2>&1 || { tail -40 log; exit 1; }
mkdir -p "$D/boot/system/develop/lib" "$D/boot/system/develop/headers"
cp .libs/libgmp.a "$D/boot/system/develop/lib/"
cp gmp.h "$D/boot/system/develop/headers/"
tar -cf /out/gmp.tar -C "$D" .
stamp done
