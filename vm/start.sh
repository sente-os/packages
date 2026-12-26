#!/bin/sh
# In the system, as it starts, from the job vm/image.sh gives it: runs
# vm/check.sh, of the disk given beside its own, and says what it says on the
# serial port, for vm/run.sh.
exec > /dev/dprintf 2>&1
export HOME=/boot/home USER=user
. /boot/system/boot/SetupEnvironment
mkdir -p /given
for disk in $(find /dev/disk -name raw); do
	mount -ro -t bfs "$disk" /given 2> /dev/null && break
done
{ /bin/bash /given/check.sh; echo "finished: $?"; } 2>&1 | while IFS= read -r line; do
	echo "SENTE: $line"
done
