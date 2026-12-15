#!/bin/bash
# The disks the apps are built in, one a system, kept in sente-os/packages'
# release "toolchain": vm/disk.sh make|get|put TARGET.
#
# make: the system as its makers release it, installed on a new disk of 12 GiB
# (vm/layout.py, vm/install.sh) to run vm/boot.sh at boot, with what
# vm/setup.sh installs; or the disk last kept, set up again, when it starts
# from the same release and FRESH is not "true". Both are made the same way:
# Haiku R1/beta6 from haiku-os.org, air/OS from its release. The Haiku that
# installs them is the disk cross-platform-actions installs Haiku on, which
# has ssh; nothing of it is kept.
# get: the disk last kept, as out/TARGET.qcow2.
# put: keeps out/TARGET.qcow2, in parts GitHub's limit allows, named in
# TARGET.disk with their SHA-256, and the packages of ours it was made with.
set -euo pipefail
cd "$(dirname "$0")/.."
command=$1 target=$2
repository=sente-os/packages release=toolchain
HELPER_URL=https://github.com/cross-platform-actions/haiku-builder/releases/download/v0.2.0/haiku-r1beta6-x86-64.qcow2
HELPER_SHA256=ea06282c9c17ab9e9f87ef0a500effb18a4490633329590a2c89ab36723a6c59
case $target in
haiku-x86_64) arch=x86_64 name=Haiku tools="ocaml dune opam"
	image_url=https://haiku-release.cdn.haiku-os.org/r1beta6/haiku-r1beta6-x86_64-anyboot.iso
	image_sha256=bb7743474fd175aea511be1799764ba054465285bbdf54c4722ca61d1fb4f5c9 ;;
airos-arm64) arch=arm64 name=airOS
	tools="gzip tar bzip2 xz patch diffutils libarchive pkgconf cmake ocaml dune opam libglvnd_devel"
	image_url=https://github.com/airos-works/haiku/releases/download/image-arm64-20261215020100-04337216f5/airos-arm64.iso.xz
	image_sha256=3ef99b4e3d1bb3da1580417ae168989e223eaac0adb0d07c5d9d98ae65fa00b5 ;;
*) echo "no system $target" >&2; exit 1 ;;
esac
# What a disk starts from, which a disk last kept names.
from="$image_sha256 installed"
mkdir -p out/tools
gh() { command gh "$@" -R $repository; }

download() { # URL SHA256 FILE
	curl -fsSL --retry 5 --retry-all-errors -o "$3" "$1"
	echo "$2  $3" | sha256sum -c --quiet
}

get() {
	gh release download $release -p "$target.disk" -O out/disk.list --clobber
	: > "out/$target.qcow2"
	tail -n +2 out/disk.list | while read -r sum part; do
		gh release download $release -p "$part" -O out/part --clobber
		echo "$sum  out/part" | sha256sum -c --quiet
		cat out/part >> "out/$target.qcow2"
	done
	rm out/part
	ls -l "out/$target.qcow2"
}

haiku_ssh() {
	sshpass -p vagrant ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null \
		-o LogLevel=ERROR -o ConnectTimeout=10 -p 2222 user@127.0.0.1 "$@"
}

# Starts the helper, with the disks given, and runs vm/install.sh in it by ssh,
# then shuts it down.
in_helper() { # EXTRA_DISK...
	local qemu
	qemu=$(bash vm/qemu.sh helper out/helper.qcow2 "$@")
	for _ in $(seq 120); do haiku_ssh true < /dev/null 2> /dev/null && break; sleep 5; done
	local file
	for file in boot hook install; do haiku_ssh "cat > /tmp/$file.sh" < vm/$file.sh; done
	haiku_ssh bash /tmp/install.sh $name /tmp/hook.sh /tmp/boot.sh < /dev/null
	haiku_ssh 'shutdown -q' < /dev/null || true
	for _ in $(seq 60); do kill -0 "$qemu" 2> /dev/null || return 0; sleep 5; done
	kill "$qemu"
}

make() {
	if [ "${FRESH:-}" != true ] && get 2> /dev/null && grep -qx "from $from" out/disk.list; then
		echo "setting up the disk last kept again"
	else
		echo "making the disk from the system's release"
		download "$HELPER_URL" "$HELPER_SHA256" out/helper.qcow2
		case $image_url in
		*.xz) download "$image_url" "$image_sha256" out/image.iso.xz && xz -dT0 out/image.iso.xz ;;
		*) download "$image_url" "$image_sha256" out/image.iso ;;
		esac
		python3 vm/layout.py out/image.iso out/disk.raw
		in_helper out/image.iso out/disk.raw
		grep -aq 'x-vnd.sente-build' out/disk.raw
		qemu-img convert -O qcow2 out/disk.raw "out/$target.qcow2"
		rm out/image.iso out/disk.raw out/helper.qcow2
	fi
	# Ours, kept beside the disks, and the OCaml libraries of the build tools
	# this replaces, which a first disk starts from.
	for name in $tools; do
		gh release download $release -p "$name-*-$arch.hpkg" -D out/tools --skip-existing 2> /dev/null || true
	done
	if gh release download $release -p "$target.tar" -O out/old.tar 2> /dev/null; then
		mkdir -p out/old && tar -xf out/old.tar -C out/old
		cp -n out/old/tools/*.hpkg out/tools/ 2> /dev/null || true
		cp out/old/libraries/opam.tar.gz out/libraries.tar.gz 2> /dev/null || true
		rm -rf out/old out/old.tar
	fi
	echo "$tools" | tr ' ' '\n' > out/tools/list
	(cd out/tools && ls -- *.hpkg 2> /dev/null || true) > out/tools/files
	for name in $tools; do
		grep -q "^$name-" out/tools/files || bash scripts/fetch.sh "$name"
	done
	bash scripts/fetch.sh pdfhummus
	# Again when the system asks to start again (vm/setup.sh).
	bash vm/run.sh "$target" setup || { [ -f out/finished-3 ] && bash vm/run.sh "$target" setup; }
}

put() {
	local stamp=${GITHUB_RUN_ID:-$(date +%s)} part
	qemu-img convert -c -O qcow2 "out/$target.qcow2" out/disk.qcow2
	(cd out && split -b 1900M -d disk.qcow2 "$target-$stamp.qcow2.")
	echo "from $from" > "out/$target.disk"
	for part in out/"$target-$stamp".qcow2.*; do
		gh release upload $release "$part"
		echo "$(sha256sum "$part" | cut -d' ' -f1) ${part##*/}" >> "out/$target.disk"
	done
	for tool in out/tools/*-"$arch".hpkg; do
		gh release view $release --json assets --jq '.assets[].name' | grep -qxF "${tool##*/}" \
			|| gh release upload $release "$tool"
	done
	# The disk before stays, for builds that began with it: its parts are
	# deleted only when a later disk replaces this one.
	local keep=""
	if gh release download $release -p "$target.disk" -O out/previous.disk --clobber 2> /dev/null; then
		keep=$(tail -n +2 out/previous.disk | cut -d' ' -f2)
	fi
	gh release upload $release "out/$target.disk" --clobber
	gh release view $release --json assets --jq '.assets[].name' \
		| { grep -E "^$target-[0-9]+\.qcow2\.[0-9]+$" || true; } | { grep -v "^$target-$stamp\." || true; } \
		| { grep -vxF "$keep" || true; } \
		| while read -r old; do gh release delete-asset $release "$old" -y; done
	cat "out/$target.disk"
}

$command
