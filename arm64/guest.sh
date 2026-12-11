#!/bin/bash
# In air/OS: builds the apps, and times each step.
host=http://10.0.2.2:8000
finish() { echo "finished: $1"; curl -sS -T /dev/null "$host/out/finished-$1"; }
trap 'finish $?' EXIT
set -eo pipefail
. /boot/system/boot/SetupEnvironment
set -u
# The system changes packages of its own as it first starts, and refuses others'
# meanwhile.
install() {
	local try
	for try in $(seq 30); do
		pkgman install -y "$@" 2>&1 | tee /tmp/pkgman.log && return
		grep -q 'already in progress' /tmp/pkgman.log || return 1
		sleep 10
	done
	return 1
}
step() { echo "== $(date +%T) $*"; }

# air/OS starts in 1970 here, when no certificate is valid.
date -u -s "@$(curl -fsS $host/out/now)"
step system; uname -a; date; df -h /boot || df; nproc || true
step packages of air/OS
install gcc make gcc_syslibs_devel m4 zlib_devel
step packages of ours
mkdir -p /boot/home/tools && cd /boot/home/tools
for p in $(curl -fsS $host/out/tools/list); do
	curl -fsS -O "$host/out/tools/$p"
done
for n in gzip tar bzip2 xz patch diffutils libarchive pkgconf ocaml dune opam pdfhummus libglvnd_devel; do
	step install $n
	install "$PWD"/$n-*.hpkg
done
cd /boot/home && curl -fsS $host/out/repo.tar | tar -xf - && cd repo && mkdir -p out/packages out/release
# The one tool that is published too (ports).
mv ../tools/pdfhummus-*.hpkg out/release/ && rm -rf ../tools
step libraries
stamp=$HOME/.opam/sente-libraries
if curl -fsS $host/out/libraries/opam.tar.gz -o /tmp/opam.tar.gz; then
	tar -xzf /tmp/opam.tar.gz -C "$HOME"; rm /tmp/opam.tar.gz
fi
before=$(cat "$stamp" 2>/dev/null || true)
time bash provision/opam.sh
if [ "$(cat "$stamp")" != "$before" ]; then
	step keep libraries
	tar -czf - -C "$HOME" --exclude=.opam/download-cache .opam opam-haiku | curl -sS -T - $host/out/libraries/opam.tar.gz
fi
step ports
bash scripts/ports.sh "airos/$(getarch)"
for package in out/release/*.hpkg; do
	curl -sS -T "$package" "$host/out/release/${package##*/}"
done
for app in $(grep -v '^#' apps | cut -d' ' -f1); do
	step $app
	time bash packages/$app/build.sh || { tail -n 60 "$HOME"/src/build/$app/*.log; exit 1; }
	package=$(ls "$HOME"/src/build/out/$app-*.hpkg)
	install "$package"
	curl -sS -T "$package" "$host/out/release/${package##*/}"
done
step try
bash scripts/try.sh
step done
