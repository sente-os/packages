#!/bin/bash
# Starts a disk in QEMU, in the background, and prints its pid:
# vm/qemu.sh TARGET DISK, or vm/qemu.sh helper DISK [EXTRA_DISK...]. Both
# systems start the same way, from UEFI and an NVMe disk: Haiku's on x86_64 on
# KVM, air/OS's on arm64 emulated. The helper is the Haiku vm/disk.sh installs
# them with, from the disk cross-platform-actions installs Haiku on, with ssh
# on port 2222 and the extra disks raw, on NVMe: Haiku R1/beta6 hangs
# formatting a volume on virtio-scsi. The serial port is out/serial.log.
set -euo pipefail
cd "$(dirname "$0")/.."
target=$1 disk=$2
shift 2
: > out/serial.log
nvme=(-drive "if=none,id=disk,file=$disk,cache=unsafe" -device nvme,drive=disk,serial=sente,bootindex=1
	-nic user,model=virtio-net-pci)
case $target in
haiku-x86_64)
	cp /usr/share/OVMF/OVMF_VARS_4M.fd out/vars.fd
	args=(qemu-system-x86_64 -M q35 -accel kvm -cpu host -m 8G -smp 4
		-drive if=pflash,format=raw,readonly=on,file=/usr/share/OVMF/OVMF_CODE_4M.fd
		-drive if=pflash,format=raw,file=out/vars.fd "${nvme[@]}")
	;;
airos-arm64)
	cp /usr/share/AAVMF/AAVMF_VARS.fd out/vars.fd
	args=(qemu-system-aarch64 -M virt -cpu cortex-a72 -accel tcg,thread=multi,tb-size=1024 -m 8G -smp 4
		-drive if=pflash,format=raw,readonly=on,file=/usr/share/AAVMF/AAVMF_CODE.fd
		-drive if=pflash,format=raw,file=out/vars.fd "${nvme[@]}"
		-device qemu-xhci -device usb-kbd -device usb-tablet -device ramfb)
	;;
helper)
	args=(qemu-system-x86_64 -M q35 -accel kvm -cpu host -m 8G -smp 4
		-device virtio-scsi-pci
		-drive "if=none,id=disk,file=$disk,cache=unsafe" -device scsi-hd,drive=disk,bootindex=0
		-nic user,model=e1000,hostfwd=tcp:127.0.0.1:2222-:22)
	n=0
	for extra in "$@"; do
		n=$((n + 1))
		args+=(-drive "if=none,id=extra$n,format=raw,file=$extra,cache=unsafe" -device nvme,drive=extra$n,serial=extra$n)
	done
	;;
*) echo "no system $target" >&2; exit 1 ;;
esac
"${args[@]}" -display none -monitor none -serial file:out/serial.log > out/qemu.log 2>&1 &
echo $!
