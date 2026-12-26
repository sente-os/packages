#!/bin/bash
# Tries packages in a new system, in QEMU: vm/run.sh TARGET FILE..., each a
# package or, run once they are installed, a test cross/app.sh built. The
# system is its release's image, with a second disk that has the packages and
# vm/check.sh (vm/image.sh), started once and thrown away. What it said is in
# out/vm/TARGET/serial.log, and a picture of each window beside it. A line
# "press KEY..." it says is pressed on its keyboard, in QEMU's names for keys.
#
# On GitHub, and on a Mac, where CROSS_WORK names the volume of cross/run.sh's.
# It is started as the machine's own system where the machine has its
# architecture, and emulated, slowly, where not.
set -euo pipefail
target=$1
shift
files=()
for file in "$@"; do files+=("$(cd "$(dirname "$file")" && pwd)/${file##*/}"); done
cd "$(dirname "$0")/.."
out=${OUT:-$PWD/out/vm/$target}
rm -rf "$out" && mkdir -p "$out/given"
for file in "${files[@]}"; do
	case $file in
	*.hpkg) cp "$file" "$out/given/" ;;
	*) install -m 755 "$file" "$out/given/${file##*/}.test" ;;
	esac
done
date +%s > "$out/given/now"
echo "https://pkg.getsente.io/${target/-//}" > "$out/given/store"

engine=$(command -v docker || command -v podman)
. cross/image.sh
$engine image inspect "$image" > /dev/null 2>&1 \
	|| $engine build -q -t "$image" - < cross/Containerfile > /dev/null
$engine run --rm -e TARGET="$target" -v "$PWD:/repo:ro" \
	-v "${CROSS_WORK:-$PWD/out/cross/work}:/work" -v "$out:/out" "$image" bash /repo/vm/image.sh

# The first of these files there is: Ubuntu's, or Homebrew's.
firmware() {
	local file
	for file in "$@" ; do [ ! -f "$file" ] || { echo "$file"; return; }; done
	echo "no UEFI for $target" >&2
	return 1
}
homebrew=$(dirname "$(dirname "$(command -v qemu-img)")")/share/qemu
[ -d "$homebrew" ] || homebrew=/opt/homebrew/opt/qemu-gl/libexec/share/qemu
case $target in
*-x86_64)
	system=x86_64 machine=(-M q35) emulated="max,la57=off"
	code=$(firmware /usr/share/OVMF/OVMF_CODE_4M.fd "$homebrew/edk2-x86_64-code.fd")
	vars=$(firmware /usr/share/OVMF/OVMF_VARS_4M.fd "$homebrew/edk2-i386-vars.fd") ;;
*-arm64)
	system=aarch64 emulated=cortex-a72
	machine=(-M virt -device ramfb -device qemu-xhci -device usb-kbd -device usb-tablet)
	code=$(firmware /usr/share/AAVMF/AAVMF_CODE.fd "$homebrew/edk2-aarch64-code.fd")
	vars=$(firmware /usr/share/AAVMF/AAVMF_VARS.fd "$homebrew/edk2-arm-vars.fd") ;;
esac
cpu=host
case $(uname -s)-$(uname -m)-$system in
Darwin-arm64-aarch64) accel=hvf ;;
Linux-x86_64-x86_64 | Linux-aarch64-aarch64) [ -w /dev/kvm ] && accel=kvm || accel=tcg ;;
*) accel=tcg ;;
esac
[ $accel != tcg ] || { accel=tcg,thread=multi,tb-size=1024 cpu=$emulated; }
cp "$vars" "$out/vars" && chmod u+w "$out/vars"

: > "$out/serial.log"
# The monitor is a pipe, as a socket's path may be no longer than 104 bytes.
mkfifo "$out/monitor.in" "$out/monitor.out"
"qemu-system-$system" "${machine[@]}" -accel $accel -cpu "$cpu" -m 4G -smp 4 \
	-drive "if=pflash,format=raw,readonly=on,file=$code" \
	-drive "if=pflash,format=raw,file=$out/vars" \
	-drive "if=none,id=disk,format=raw,file=$out/image,cache=unsafe" \
	-device nvme,drive=disk,serial=sente,bootindex=1 \
	-drive "if=none,id=given,format=raw,file=$out/given-disk,readonly=on" \
	-device nvme,drive=given,serial=given \
	-nic user,model=virtio-net-pci -display none \
	-audiodev none,id=sound -device ich9-intel-hda -device hda-output,audiodev=sound \
	-monitor "pipe:$out/monitor" -serial "file:$out/serial.log" > "$out/qemu.log" 2>&1 &
qemu=$!
cat "$out/monitor.out" > /dev/null &
exec 4> "$out/monitor.in"
finish() {
	kill $qemu 2> /dev/null || true
	rm -rf "$out/image" "$out/given-disk" "$out/vars" "$out/given" "$out"/monitor.*
}
trap finish EXIT

picture() { echo "screendump $out/$1.ppm" >&4; }  # <name>
said() { grep -a '^SENTE: ' "$out/serial.log" | tr -d '\r' | sed 's/^SENTE: //' || true; }
shown=0
show() { # what it said since, and a picture of each window as it shows
	local line
	while IFS= read -r line; do
		shown=$((shown + 1))
		echo "$((SECONDS - started)) s: $line"
		case $line in
		"window "*) sleep 3; line=${line#window }; picture "${line%% *}" ;;
		"press "*) for key in ${line#press }; do echo "sendkey $key" >&4; sleep 0.1; done ;;
		"FAILED: "*) picture failed; sleep 2 ;;
		esac
	done < <(said | tail -n +$((shown + 1)))
}
started=$SECONDS
echo "$target, by $accel"
until said | grep -q '^finished: '; do
	show
	kill -0 $qemu 2> /dev/null || { echo "QEMU stopped:"; cat "$out/qemu.log"; exit 1; }
	if grep -aqE 'PANIC|Kernel Debugging Land' "$out/serial.log"; then
		echo "the system crashed:"; tail -n 60 "$out/serial.log"; exit 1
	fi
	if [ $((SECONDS - started)) -gt "${LIMIT:-1800}" ]; then
		picture late; sleep 2
		echo "not finished in ${LIMIT:-1800} s:"; tail -n 40 "$out/serial.log"; exit 1
	fi
	sleep 1
done
show
said | grep -qx 'finished: 0'
