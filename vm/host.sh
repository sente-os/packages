#!/bin/bash
# On GitHub's Ubuntu, what vm/run.sh TARGET takes: QEMU and UEFI, and KVM for
# the user.
set -euo pipefail
case $1 in
*-x86_64) packages="qemu-system-x86 ovmf" ;;
*-arm64) packages="qemu-system-arm qemu-efi-aarch64 ipxe-qemu" ;;
esac
sudo apt-get update -q > /dev/null
sudo apt-get install -qy --no-install-recommends $packages qemu-utils > /dev/null
[ ! -e /dev/kvm ] || sudo chmod 666 /dev/kvm
