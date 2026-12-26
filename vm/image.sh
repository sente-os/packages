#!/bin/bash
# In the container cross/run.sh's steps run in: the two disks vm/run.sh starts.
# /out/image is $TARGET's release image, as its makers release it, but that it
# starts vm/start.sh by itself; that it has a desktop, not the welcome it opens
# with when no language is chosen; and that it says on the serial port what it
# does, which Haiku's does not. /out/given-disk has what is in /out/given, with
# vm/check.sh: apart, as Haiku's image has little room.
. /repo/cross/common.sh
image=$(fetch $IMAGE)
case $image in
*.xz) xz -dkcT0 "$image" > /out/image ;;
*) cp "$image" /out/image ;;
esac
# Haiku's volume is the image's partition of type 0xeb.
offset=$(python3 -I - /out/image <<'PY'
import struct, sys
table = open(sys.argv[1], "rb").read(512)[446:510]
entries = [table[i:i + 16] for i in range(0, 64, 16)]
print(next(struct.unpack("<I", e[8:12])[0] * 512 for e in entries if e[4] == 0xEB))
PY
)

# A command of bfs_shell's that fails keeps the volume from being unmounted,
# and all that was written is then lost: so any failure is one of this.
bfs() { # <argument>...: runs what it reads
	{ cat; echo quit; } | bfs_shell "$@" > "$ours/log" 2>&1 || true
	if grep -qE 'Error|rror:' "$ours/log"; then cat "$ours/log" >&2; exit 1; fi
}

ours=$(mktemp -d)
cat > "$ours/launch" <<'J'
job x-vnd.sente-check {
	launch /bin/sh /boot/home/start.sh
	on initial_volumes_mounted
}
J
cp /repo/vm/start.sh "$ours/start"
echo "serial_debug_output true" > "$ours/kernel"
: > "$ours/locale"
settings=/myfs/home/config/settings
bfs --start-offset "$offset" /out/image <<C
mkdir /myfs/system/settings/launch
cp :$ours/launch /myfs/system/settings/launch/sente-check
cp :$ours/start /myfs/home/start.sh
rm $settings/kernel/drivers/kernel
cp :$ours/kernel $settings/kernel/drivers/kernel
cp :$ours/locale "$settings/Locale settings"
C

cp -R /out/given "$ours/given"  # its attributes are kept where it is local
cp /repo/vm/check.sh "$ours/given/"
truncate -s $(($(du -sm "$ours/given" | cut -f1) + 64))M /out/given-disk
bfs_shell --initialize /out/given-disk given < /dev/null > "$ours/log" 2>&1 \
	|| { cat "$ours/log" >&2; exit 1; }
for file in "$ours"/given/*; do echo "cp :$file /myfs/${file##*/}"; done | bfs /out/given-disk
# The user's who asked for them, as docker's are root's.
chown --reference=/out /out/image /out/given-disk
