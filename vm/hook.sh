#!/bin/bash
# In Haiku: makes the system on the volume mounted at $1 run vm/boot.sh, from
# $2, at every boot.
set -euo pipefail
volume=$1 boot=$2
mkdir -p "$volume/system/settings/launch" "$volume/home"
cp "$boot" "$volume/home/sente-build.sh"
cat > "$volume/system/settings/launch/sente-build" <<'J'
job x-vnd.sente-build {
	launch /bin/sh /boot/home/sente-build.sh
	on initial_volumes_mounted
}
J
sync
