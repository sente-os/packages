#!/bin/bash
# Boots air/OS, emulated, has it run guest.sh, and waits for it to finish.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p out/release out/libraries
(cd out/tools && ls -- *.hpkg > list)
tar -cf out/repo.tar --exclude=./out --exclude=./.git --transform 's,^\.,repo,' .
cp out/tools/pdfhummus-*.hpkg out/release/
if [ ! -f out/libraries/opam.tar.gz ]; then cp out/tools/libraries.tar.gz out/libraries/opam.tar.gz; fi
python3 arm64/serve.py > out/serve.log 2>&1 &
cp /usr/share/AAVMF/AAVMF_VARS.fd out/vars.fd
qemu-img create -q -f qcow2 -F qcow2 -b "$PWD/out/image/airos.qcow2" out/disk.qcow2
date +%s > out/now
: > out/serial.log
qemu-system-aarch64 -M virt -cpu cortex-a72 -accel tcg,thread=multi,tb-size=1024 -m 8G -smp 4 \
	-drive if=pflash,format=raw,readonly=on,file=/usr/share/AAVMF/AAVMF_CODE.fd \
	-drive if=pflash,format=raw,file=out/vars.fd \
	-drive if=none,id=disk,file=out/disk.qcow2,cache=unsafe -device nvme,drive=disk,serial=airos,bootindex=1 \
	-device qemu-xhci -device usb-kbd -device usb-tablet -device ramfb \
	-nic user,model=virtio-net-pci -display none -monitor none \
	-serial file:out/serial.log &
qemu=$!
(while sleep 1; do date +%s > out/now.new; mv out/now.new out/now; done) &
started=$SECONDS
tail -F out/serial.log | grep --line-buffered -aE 'SENTE:|PANIC|Kernel Debugging Land' &
until ls out/finished-* > /dev/null 2>&1; do
	kill -0 $qemu || { echo "QEMU stopped"; exit 1; }
	if grep -aqE 'PANIC|Kernel Debugging Land' out/serial.log; then sleep 5; tail -n 60 out/serial.log; exit 1; fi
	if ! grep -aq 'SENTE: booted' out/serial.log && [ $((SECONDS - started)) -gt 1200 ]; then
		echo "air/OS did not start in 20 minutes"; tail -n 60 out/serial.log; exit 1
	fi
	sleep 5
done
echo "took $((SECONDS - started)) s"
kill $qemu
[ -f out/finished-0 ]
