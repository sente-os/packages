#!/bin/bash
# What pkgman reads of $TARGET's repository, from the packages store/gather.sh
# put in out/store: its index, as /out/repo.
. /repo/cross/common.sh
cp -R "/repo/out/store/$REPOSITORY" /tmp/store && cd /tmp/store
package_repo create -q repo.info packages/*.hpkg
package_repo list repo
cp repo /out/repo
