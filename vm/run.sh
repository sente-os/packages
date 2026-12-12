#!/bin/bash
# Runs a job in a system's disk, out/TARGET.qcow2, and waits for it:
# vm/run.sh TARGET JOB [APP]. The job is vm/JOB.sh, run in the system as it
# boots, from a copy of this repository with src/ in it, and out/store served. What it
# makes is in out/result; out/job.log is what it said. The setup job changes
# the disk itself, every other job a copy.
set -euo pipefail
cd "$(dirname "$0")/.."
target=$1 job=$2 app=${3:-}
mkdir -p out/result out/tools
(cd out/result && { ls -- *.hpkg 2> /dev/null || true; }) > out/result.list
[ ! -d out/store ] || (cd out && find store -type f) > out/store.list
cat > out/job.sh <<J
#!/bin/bash
set -o pipefail
host=http://10.0.2.2:8000
curl -sS -T /dev/null \$host/out/booted
# All it says, in its log, sent as it goes for vm/run.sh to show.
: > /tmp/job.log
(while sleep 15; do curl -sS -T /tmp/job.log \$host/out/job.log; done) &
sender=\$!
{
. /boot/system/boot/SetupEnvironment
# air/OS starts in 1970 here, when no certificate is valid.
date -u -s "@\$(curl -fsS \$host/out/now)" > /dev/null
# air/OS has no tar until ours is installed (vm/setup.sh).
if ! command -v tar > /dev/null; then
	file=\$(curl -fsS \$host/out/tools/files | grep '^tar-')
	curl -fsS -o /tmp/\$file \$host/out/tools/\$file
	# The system changes packages of its own as it first starts, and refuses
	# others' meanwhile.
	for _ in \$(seq 30); do
		pkgman install -y /tmp/\$file 2>&1 | tee /tmp/pkgman.log && break
		grep -q 'already in progress' /tmp/pkgman.log || break
		sleep 10
	done
	command -v tar > /dev/null || { echo "tar did not install" >&2; exit 1; }
fi
rm -rf /boot/home/repo && mkdir -p /boot/home/repo && cd /boot/home/repo
curl -fsS \$host/out/repo.tar | tar -xf -
JOB=$job APP=$app TARGET=$target bash vm/$job.sh
} 2>&1 | tee /tmp/job.log
code=\$?
kill \$sender
curl -sS -T /tmp/job.log \$host/out/job.log
echo "finished: \$code"
curl -sS -T /dev/null \$host/out/finished-\$code
if [ $job = setup ]; then sync; shutdown -q; fi
J
rm -f out/finished-* out/booted out/job.log
tar -cf out/repo.tar --exclude=./out --exclude=./.git .
python3 vm/serve.py > out/serve.log 2>&1 &
serve=$!
(while sleep 1; do date +%s > out/now.new; mv out/now.new out/now; done) &
clock=$!
disk=out/$target.qcow2
if [ "$job" != setup ]; then
	qemu-img create -q -f qcow2 -F qcow2 -b "$PWD/$disk" out/run.qcow2
	disk=out/run.qcow2
fi
qemu=$(bash vm/qemu.sh "$target" "$disk")
trap 'kill $serve $clock $qemu 2> /dev/null || true' EXIT
started=$SECONDS shown=0
# What it has said since it last sent its log.
show() {
	[ -f out/job.log ] || return 0
	tail -n +$((shown + 1)) out/job.log
	shown=$(wc -l < out/job.log)
}
until ls out/finished-* > /dev/null 2>&1; do
	show
	kill -0 "$qemu" 2> /dev/null || { echo "QEMU stopped"; cat out/qemu.log; exit 1; }
	if grep -aqE 'PANIC|Kernel Debugging Land' out/serial.log; then sleep 5; tail -n 60 out/serial.log; exit 1; fi
	if [ ! -f out/booted ] && [ $((SECONDS - started)) -gt 1200 ]; then
		echo "the system did not start in 20 minutes"; tail -n 60 out/serial.log; exit 1
	fi
	sleep 5
done
show
echo "took $((SECONDS - started)) s"
if [ "$job" = setup ]; then
	# Shut down, so that the disk is whole.
	for _ in $(seq 120); do kill -0 "$qemu" 2> /dev/null || break; sleep 5; done
fi
kill "$qemu" 2> /dev/null || true
rm -f out/run.qcow2
[ -f out/finished-0 ]
