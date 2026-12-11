#!/bin/bash
# In air/OS: builds Spotty, and times each step of it.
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
for n in gzip tar bzip2 xz patch diffutils libarchive pkgconf ocaml dune opam; do
	step install $n
	install "$PWD"/$n-*.hpkg
done
rm -f ./*.hpkg
step compare processors
cd /tmp && printf 'let rec f n = if n < 2 then n else f (n-1) + f (n-2)\nlet () = print_int (f 35)\n' > fib.ml
time ocamlfind ocamlopt fib.ml 2>/dev/null || time ocamlopt fib.ml
time ./a.out
cd /boot/home && curl -fsS $host/out/repo.tar | tar -xf - && cd repo && mkdir -p out/packages
step libraries
if curl -fsS $host/out/libraries/opam.tar.gz -o /tmp/opam.tar.gz; then
	tar -xzf /tmp/opam.tar.gz -C "$HOME"; rm /tmp/opam.tar.gz
fi
time bash provision/opam.sh
step keep libraries
tar -czf - -C "$HOME" --exclude=.opam/download-cache .opam opam-haiku | curl -sS -T - $host/out/libraries/opam.tar.gz
step spotty
time bash packages/spotty/build.sh || { tail -n 60 "$HOME"/src/build/spotty/*.log; exit 1; }
for p in "$HOME"/src/build/out/spotty-*.hpkg; do curl -sS -T "$p" "$host/out/release/${p##*/}"; done
step done
