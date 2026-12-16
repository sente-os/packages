#!/bin/bash
# Once: Haiku's own tools, built for Linux, into /work/haiku: rc, xres,
# addattr, mimeset and package, which make a package; package_repo, which
# makes a repository's index; and bfs_shell, which reads a system's image.
# One set serves every target. Built in the container, as they keep a file's
# attributes, by its inode, in the folder they were configured in: each build
# has its own.
. /repo/cross/common.sh
want="$HAIKU_REVISION $(sha256sum < "$0")"
mkdir -p $HAIKU_TOOLS && cd $HAIKU_TOOLS
[ "$(cat /work/haiku/built-from 2> /dev/null)" != "$want" ] || exit 0
stamp "Haiku's tools"
checkout https://github.com/airos-works/haiku $HAIKU_REVISION /work/source/haiku
checkout https://github.com/airos-works/buildtools $BUILDTOOLS_REVISION /work/source/buildtools
(cd /work/source/buildtools/jam && make -s && ./jam0 -sBINDIR=/usr/local/bin install) > /dev/null 2>&1
{ /work/source/haiku/configure --host-only --no-full-xattr \
  && jam -q -j"$JOBS" '<build>package' '<build>rc' '<build>xres' '<build>mimeset' '<build>bfs_shell' '<build>addattr' '<build>package_repo'
} > tools.log 2>&1 || { tail -40 tools.log; exit 1; }
rm -rf /work/haiku && mkdir -p /work/haiku/bin /work/haiku/lib
T=$(echo objects/linux/*/release/tools)
cp "$T"/{rc/rc,xres,mimeset,package/package,bfs_shell/bfs_shell,addattr/addattr,package_repo/package_repo} /work/haiku/bin/
cp objects/linux/lib/*_build.so /work/haiku/lib/
# Each finds its libraries beside it, and so runs by its name alone.
patchelf --force-rpath --set-rpath '$ORIGIN/../lib' /work/haiku/bin/* /work/haiku/lib/*
echo "$want" > /work/haiku/built-from
stamp done
