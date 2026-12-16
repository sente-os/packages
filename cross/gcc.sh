#!/bin/bash
# The C and C++ cross-compiler for $ARCH, into /work/gcc/$ARCH, by the system's
# own script; kept until its source's revision or this script changes.
. /repo/cross/common.sh
want="$BUILDTOOLS_REVISION $HAIKU_REVISION $(sha256sum < "$0")"
[ "$(cat $G/built-from 2> /dev/null)" != "$want" ] || exit 0
stamp "gcc for $ARCH: its source"
checkout https://github.com/airos-works/haiku $HAIKU_REVISION /work/source/haiku
checkout https://github.com/airos-works/buildtools $BUILDTOOLS_REVISION /work/source/buildtools
stamp "gcc for $ARCH"
B=/work/build/gcc-$ARCH
rm -rf $B $G && mkdir -p $B $(dirname $G) && cd $B
/work/source/haiku/configure --distro-compatibility compatible --no-full-xattr \
	--cross-tools-source /work/source/buildtools --build-cross-tools $ARCH -j"$JOBS" > ../gcc-$ARCH.log 2>&1 \
	|| { tail -40 ../gcc-$ARCH.log; exit 1; }
mv cross-tools-$ARCH $G
rm -rf $B && echo "$want" > $G/built-from
stamp done
