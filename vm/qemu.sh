#!/bin/bash
# Starts a system's disk in QEMU, in the background, and prints its pid:
# vm/qemu.sh TARGET DISK [EXTRA_DISK]. Haiku's on x86_64 runs on KVM, air/OS's
# on arm64 emulated. Its serial port is out/serial.log; Haiku's ssh, where a
# disk has it, is on port 2222.
set -euo pipefail
cd "$(dirname "$0")/.."
target=$1 disk=$2 extra=${3:-}
: > out/serial.log
case $target in
haiku-x86_64)
	args=(qemu-system-x86_64 -M q35 -accel kvm -cpu host -m 8G -smp 4
		-device virtio-scsi-pci
		-drive "if=none,id=disk,file=$disk,cache=unsafe" -device scsi-hd,drive=disk,bootindex=0
		-nic user,model=e1000,hostfwd=tcp:127.0.0.1:2222-:22)
	[ -z "$extra" ] || args+=(-drive "if=none,id=extra,format=raw,file=$extra,cache=unsafe"
		-device scsi-hd,drive=extra)
	;;
airos-arm64)
	cp /usr/share/AAVMF/AAVMF_VARS.fd out/vars.fd
	args=(qemu-system-aarch64 -M virt -cpu cortex-a72 -accel tcg,thread=multi,tb-size=1024 -m 8G -smp 4
		-drive if=pflash,format=raw,readonly=on,file=/usr/share/AAVMF/AAVMF_CODE.fd
		-drive if=pflash,format=raw,file=out/vars.fd
		-drive "if=none,id=disk,file=$disk,cache=unsafe" -device nvme,drive=disk,serial=airos,bootindex=1
		-device qemu-xhci -device usb-kbd -device usb-tablet -device ramfb
		-nic user,model=virtio-net-pci)
	;;
*) echo "no system $target" >&2; exit 1 ;;
esac
"${args[@]}" -display none -monitor none -serial file:out/serial.log > out/qemu.log 2>&1 &
echo $!
