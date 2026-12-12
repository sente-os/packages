#!/bin/bash
# In the Haiku vm/disk.sh starts, with a system's release image and a new disk
# attached: installs that system on the new disk's volume, which vm/layout.py
# marked, as Haiku's Installer does, and makes it run vm/boot.sh, from $3, at
# every boot: vm/install.sh NAME HOOK BOOT. A system started from its image
# keeps nothing it writes; one installed does.
set -euo pipefail
name=$1 hook=$2 boot=$3
mkdir -p /source /target
source= target=
for device in $(find /dev/disk ! -type d ! -name raw); do
	if [ "$(head -c 16 "$device" 2> /dev/null | tr -d '\0')" = SENTE-NEW-VOLUME ]; then
		target=$device
	elif [ -z "$source" ] && mount -ro -t bfs "$device" /source 2> /dev/null; then
		if [ -d /source/system/packages ]; then source=$device; else unmount /source; fi
	fi
done
echo "installing $source on $target"
[ -n "$source" ] && [ -n "$target" ]
mkfs -t bfs -q "$target" "$name"
mount "$target" /target
copyattr -d -r /source/. /target/
bash "$hook" /target "$boot"
ls /target/system/packages | wc -l
unmount /target
unmount /source
