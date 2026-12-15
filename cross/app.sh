#!/bin/bash
# An app's package for $TARGET, built on Linux: app.sh <name>, by its recipe,
# package/build.sh, with packages/cross.sh, to which the exports below are.
# Its source is src/<name>, as its repository has it.
. /repo/cross/common.sh
use_sysroot
name=$1
R=/build
mkdir -p $R/src "$HOME"
cp -R /repo/packages $R/packages
cp -R "/repo/src/$name" "$R/src/$name"
cp -R "/repo/src/$name/package" "$R/packages/$name"

export TARGET TRIPLE ARCH JOBS WORKSPACE=$L BUILD_FOLDER=_build-$TARGET

stamp "$name"
W=$HOME/src/build
bash "$R/packages/$name/build.sh" \
  || { for log in "$W/$name"/*.log; do echo "== $log"; tail -60 "$log"; done; exit 1; }
mkdir -p /out/packages && cp "$W"/out/*.hpkg /out/packages/
stamp done
