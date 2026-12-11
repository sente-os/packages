#!/bin/bash
# In Haiku's VM: makes an air/OS volume, out/image/bfs.img, run what the
# computer it is booted under serves (guest.sh), at every boot.
set -euxo pipefail
cd "$(dirname "$0")/.."
df -h . || df
diskimage register out/image/bfs.img
sleep 2
ls -R /dev/disk/virtual
raw=$(ls /dev/disk/virtual/files/*/raw | tail -1)
mkdir -p /airos
mount -t bfs "$raw" /airos
ls /airos /airos/home /airos/system
mkdir -p /airos/system/settings/launch
cp arm64/boot.sh /airos/home/sente-build.sh
cat > /airos/system/settings/launch/sente-build <<'J'
job x-vnd.sente-build {
	launch /bin/sh /boot/home/sente-build.sh
	on initial_volumes_mounted
}
J
sync
unmount /airos
touch out/image/bfs.img
