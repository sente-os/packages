# What the jobs share, in the system: pkgman, retried while the system is busy
# with its own packages as it first starts, and the host's files.
host=http://10.0.2.2:8000
install() {
	local try
	for try in $(seq 30); do
		pkgman install -y "$@" 2>&1 | tee /tmp/pkgman.log && return
		grep -q 'already in progress' /tmp/pkgman.log || return 1
		sleep 10
	done
	return 1
}
# Installs a package's file unless it is installed: pkgman fails on one whose
# file is in the system already.
install_file() {
	[ -e "/boot/system/packages/${1##*/}" ] || install "$PWD/$1"
}
fetch() { curl -fsS -o "$2" "$host/out/$1"; }
put() { curl -fsS -T "$1" "$host/out/$2"; }
# A step, said, and the log so far sent, for vm/run.sh to show.
step() {
	echo "== $(date +%T) $*"
	curl -sS -T /tmp/job.log "$host/out/job.log" || true
}
