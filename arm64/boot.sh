#!/bin/sh
# In air/OS, at boot: fetches what to do from the computer QEMU runs on.
exec > /dev/dprintf 2>&1
echo "SENTE: booted"
until curl -fsS http://10.0.2.2:8000/arm64/guest.sh -o /tmp/guest.sh; do sleep 5; done
export HOME=/boot/home USER=user
/bin/bash /tmp/guest.sh 2>&1 | sed -u 's/^/SENTE: /'
