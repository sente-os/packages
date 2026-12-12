#!/bin/bash
# The disks the apps are built in, one a system, kept in sente-os/packages'
# release "toolchain": vm/disk.sh make|get|put TARGET.
#
# make: the system as its makers release it, run vm/boot.sh at boot, with
# what vm/setup.sh installs; or the disk last kept, set up again, when it
# starts from the same release and FRESH is not "true". Haiku's starts from
# the disk cross-platform-actions installs Haiku R1/beta6 on, which has ssh;
# air/OS's from its image, which that Haiku changes.
# get: the disk last kept, as out/TARGET.qcow2.
# put: keeps out/TARGET.qcow2, in parts GitHub's limit allows, named in
# TARGET.disk with their SHA-256, and the packages of ours it was made with.
set -euo pipefail
cd "$(dirname "$0")/.."
command=$1 target=$2
repository=sente-os/packages release=toolchain
HAIKU_URL=https://github.com/cross-platform-actions/haiku-builder/releases/download/v0.2.0/haiku-r1beta6-x86-64.qcow2
HAIKU_SHA256=ea06282c9c17ab9e9f87ef0a500effb18a4490633329590a2c89ab36723a6c59
AIROS_RELEASE=image-arm64-20261210060858-54db0e0555
AIROS_SHA256=f5baf673251e5699f20dbb4b7863db4d307a72f7019dd002621a8da5c22843df
case $target in
haiku-x86_64) arch=x86_64 from=$HAIKU_SHA256 tools="ocaml dune opam" ;;
airos-arm64) arch=arm64 from=$AIROS_SHA256
	tools="gzip tar bzip2 xz patch diffutils libarchive pkgconf cmake ocaml dune opam libglvnd_devel" ;;
*) echo "no system $target" >&2; exit 1 ;;
esac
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

# Starts Haiku's disk, with another, and runs what stdin says in it by ssh,
# then shuts it down.
in_haiku() { # DISK [EXTRA_DISK]
	local qemu
	qemu=$(bash vm/qemu.sh haiku-x86_64 "$@")
	for _ in $(seq 120); do haiku_ssh true < /dev/null 2> /dev/null && break; sleep 5; done
	haiku_ssh 'cat > /tmp/boot.sh' < vm/boot.sh
	haiku_ssh 'cat > /tmp/hook.sh' < vm/hook.sh
	haiku_ssh bash -s
	haiku_ssh 'shutdown -q' < /dev/null || true
	for _ in $(seq 60); do kill -0 "$qemu" 2> /dev/null || return 0; sleep 5; done
	kill "$qemu"
}

make() {
	if [ "${FRESH:-}" != true ] && get 2> /dev/null && grep -qx "from $from" out/disk.list; then
		echo "setting up the disk last kept again"
	else
		echo "making the disk from the system's release"
		download "$HAIKU_URL" "$HAIKU_SHA256" out/haiku.qcow2
		case $target in
		haiku-x86_64)
			mv out/haiku.qcow2 "out/$target.qcow2"
			echo 'bash /tmp/hook.sh /boot /tmp/boot.sh' | in_haiku "out/$target.qcow2"
			;;
		airos-arm64)
			download "https://github.com/airos-works/haiku/releases/download/$AIROS_RELEASE/airos-arm64.iso.xz" \
				$AIROS_SHA256 out/airos.iso.xz
			xz -dT0 out/airos.iso.xz
			# Its system's volume: 8192 sectors in, 6291456 long.
			dd if=out/airos.iso of=out/bfs.img bs=1M skip=4 count=3072 status=none
			in_haiku out/haiku.qcow2 out/bfs.img <<-'J'
				set -eux
				mkdir -p /airos
				for raw in $(find /dev/disk -name raw); do
					if mount -t bfs "$raw" /airos 2> /dev/null; then
						[ -d /airos/system/packages ] && break
						unmount /airos
					fi
				done
				bash /tmp/hook.sh /airos /tmp/boot.sh
				unmount /airos
			J
			grep -aq 'x-vnd.sente-build' out/bfs.img
			dd if=out/bfs.img of=out/airos.iso bs=1M seek=4 conv=notrunc status=none
			qemu-img convert -O qcow2 out/airos.iso "out/$target.qcow2"
			rm out/airos.iso out/bfs.img out/haiku.qcow2
			;;
		esac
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
	bash vm/run.sh "$target" setup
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
	gh release upload $release "out/$target.disk" --clobber
	# The parts of the disks before, which nothing names now.
	gh release view $release --json assets --jq '.assets[].name' \
		| { grep -E "^$target-[0-9]+\.qcow2\.[0-9]+$" || true; } | { grep -v "^$target-$stamp\." || true; } \
		| while read -r old; do gh release delete-asset $release "$old" -y; done
	cat "out/$target.disk"
}

$command
