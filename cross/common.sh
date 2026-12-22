# What every step here needs, sourced by each, in the container run.sh starts:
# /repo is this repository, /work what the steps make and /out the target's.
set -euo pipefail
shopt -s inherit_errexit  # and a failure in a $( ) ends the step, as fetch's must
. "/repo/cross/targets/$TARGET"
REPOSITORY=${TARGET/-//}  # its folder at pkg.getsente.io
JOBS=$(nproc)
# air/OS's source, which Haiku's tools and the C cross-compiler are built
# from, and its build tools, gcc and binutils with Haiku's changes.
HAIKU_REVISION=04337216f5152ecae842429db76ddcfad921af87
BUILDTOOLS_REVISION=8375c2dbeaf109c520798cb234d57f0895463201
A=/work/archives
O=/work/ocaml          # OCaml: linux/, and for Haiku a folder an architecture
L=/work/libraries      # the workspace of the apps' libraries
G=/work/gcc/$ARCH      # the C cross-compiler
HAIKU_TOOLS=/haiku-tools  # where Haiku's tools were built, and keep attributes
export PATH=$O/linux/bin:$G/bin:/work/haiku/bin:$PATH
export OCAMLFIND_CONF=$O/findlib-$ARCH.conf
mkdir -p $A $HAIKU_TOOLS/attributes

# What another container made is not kept: it was built with other tools.
container=$(sha256sum < /repo/cross/Containerfile)
if [ "$(cat /work/container 2> /dev/null)" != "$container" ]; then
	rm -rf /work/gcc /work/haiku $O $L
	echo "$container" > /work/container
fi

t0=$(date +%s); stamp() { echo "== $(date +%T) +$(($(date +%s) - t0))s $*"; }

# Sente's copy of each archive it is built from, named by its SHA-256 in
# sente-os/packages' release "sources", which scripts/sources.sh keeps:
# fetched first, so that a build never hangs on a server of another's.
KEPT=https://github.com/sente-os/packages/releases/download/sources

fetch() { # <url> <sha256>: prints its file, fetched once, checked each time
	local file=$A/${2:0:12}-${1##*/}
	if [ ! -f "$file" ]; then
		curl -fsSL --retry 3 -o "$file.part" "$KEPT/$2" 2> /dev/null \
			|| curl -fsSL --retry 5 --retry-all-errors -o "$file.part" "$1"
		echo "$2  $file.part" | sha256sum -c --quiet - >&2
		mv "$file.part" "$file"
	fi
	echo "$2  $file" | sha256sum -c --quiet - >&2
	echo "$file"
}

source_of() { # <name>: its archive, as the file sources pins it
	fetch $(awk -v n="$1" '$1 == n { print $2, $3 }' /repo/cross/sources)
}

checkout() { # <url> <revision> <folder>: that revision alone
	[ "$(git -C "$3" rev-parse HEAD 2> /dev/null)" = "$2" ] && return
	rm -rf "$3" && git init -q "$3"
	git -C "$3" fetch -q --depth 1 "$1" "$2"
	git -C "$3" checkout -q FETCH_HEAD
}

# The target's headers and libraries, at /sysroot, in this container alone, so
# that one compiler serves every system; at /boot/system too, where the system
# itself has them, for what names one by its whole path; and gcc's shared libraries where the
# link looks for them, as Haiku's gcc has them: ours has none, and its static
# ones would put a second copy of what unwinds an exception in a program.
use_sysroot() {
	local lib
	mkdir /sysroot && tar -xf /out/sysroot.tar -C /sysroot
	ln -s /sysroot/boot/system /boot/system
	for lib in pdfhummus gmp; do
		[ ! -f /out/$lib.tar ] || tar -xf /out/$lib.tar -C /sysroot
	done
	for lib in libstdc++.so libstdc++.so.6 libgcc_s.so libgcc_s.so.1; do
		ln -sf ../../lib/$lib /sysroot/boot/system/develop/lib/$lib
	done
}
