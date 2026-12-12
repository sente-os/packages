#!/bin/bash
# On the CI's Ubuntu: what starting a system's disk takes, QEMU and UEFI for
# TARGET, KVM, and ssh with a password for the Haiku that installs it.
set -euo pipefail
target=$1
# Of the sources the runner lists, only Ubuntu's are needed.
sudo rm -f /etc/apt/sources.list.d/*microsoft*
sudo apt-get update -q > /dev/null
case $target in
haiku-x86_64) qemu="qemu-system-x86 ovmf" ;;
airos-arm64) qemu="qemu-system-arm qemu-efi-aarch64 qemu-system-x86" ;;
esac
sudo apt-get install -qy --no-install-recommends $qemu qemu-utils ipxe-qemu sshpass > /dev/null
echo 'KERNEL=="kvm", GROUP="kvm", MODE="0666", OPTIONS+="static_node=kvm"' \
	| sudo tee /etc/udev/rules.d/99-kvm.rules > /dev/null
sudo udevadm control --reload-rules
sudo udevadm trigger --name-match=kvm
