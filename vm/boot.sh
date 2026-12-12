#!/bin/sh
# At each boot of a disk vm/disk.sh made: runs the job the computer QEMU runs
# on serves (vm/run.sh), and says what it does on the serial port.
exec > /dev/dprintf 2>&1
echo "SENTE: booted"
until curl -fsS http://10.0.2.2:8000/out/job.sh -o /tmp/job.sh; do sleep 5; done
export HOME=/boot/home USER=user
/bin/bash /tmp/job.sh 2>&1 | sed -u 's/^/SENTE: /'
