# What every packages/<name>/build.sh shares. A build.sh sets NAME, VERSION,
# REVISION, SUMMARY, DESCRIPTION, LICENSE (several apart by ";"), COPYRIGHT,
# whose holders Software says made it, and HOMEPAGE, sources this, builds into
# $STAGE$PREFIX, and ends with create_package.
#
# Runs on the guest, from the copy of this repository make puts in ~/repo/<name>,
# with the release make fetched and checked (packages/<name>/source) unpacked
# in ~/repo/<name>/src/<name>, or a program of our own, packages/<name>/src,
# copied there. The package lands in ~/src/build/out.
set -Eeuo pipefail  # -E: the ERR trap below fires in functions too
trap 'echo "$NAME: failed at ${BASH_SOURCE[0]##*/}:$LINENO: $BASH_COMMAND" >&2' ERR

# The environment a Terminal has, which ssh's commands lack: LIBRARY_PATH is
# the runtime loader's search path on Haiku, and a build that exports it empty
# (opam's does) leaves every program it starts without the system's libraries.
set +u; . /boot/system/boot/SetupEnvironment; set -u  # it reads unset variables

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SRC=$REPO/src/$NAME
SOURCE=$REPO/packages/$NAME/source  # a port's release; a program of ours has none
WORK=$HOME/src/build/$NAME
STAGE=$WORK/stage
OUT=$HOME/src/build/out
ARCH=$(getarch)
PREFIX=/boot/system  # where Haiku mounts a system package's contents
JOBS=$(nproc 2>/dev/null || echo 4)

rm -rf "$WORK" && mkdir -p "$STAGE" "$OUT"
cd "$SRC"

# The packages this one needs to build (packages/<name>/needs).
bash "$REPO/packages/install_needs.sh" > "$WORK/needs.log"

# The OCaml libraries our programs are built with, for those that call it:
# those the disk has (provision/opam), then what the app in the current
# folder asks for, its .opam file's, newest first, guitype among them, which
# no disk keeps as it is released so often.
ocaml_libraries() {
	{
		bash "$REPO/provision/opam.sh"
		opam update -y open-opam
		opam install -y --deps-only ./
	} > "$WORK/opam.log" 2>&1
}

# Haiku's places for what GNU's defaults put in share/.
HAIKU_DIRS=(--prefix=$PREFIX --datarootdir=$PREFIX/data
	--mandir=$PREFIX/documentation/man --infodir=$PREFIX/documentation/info
	--docdir=$PREFIX/documentation/packages/$NAME)

# A library's runtime files go in lib/, what a build links with and includes in
# develop/: Haiku's layout, for configure.
DEVELOP_DIRS=(--libdir=$PREFIX/lib --includedir=$PREFIX/develop/headers)

# configure, make and install, the GNU way, with extra configure arguments.
gnu_build() {
	./configure "${HAIKU_DIRS[@]}" "$@" > "$WORK/configure.log"
	make -j"$JOBS" > "$WORK/build.log"
	make install DESTDIR="$STAGE" > "$WORK/install.log"
}

# Moves what links with a library (the libX.so link, .a, pkgconfig) from lib/
# to develop/lib/, leaving the runtime's libX.so.<version> in lib/, and
# headers a build put in include/ despite --includedir to develop/headers.
# libtool's .la files go: they name the lib/ the library left and the build
# compiler's own files, by paths an installed system lacks, which breaks the
# link of whatever uses them (SDL2's named gcc_bootstrap's libstdc++.la).
split_develop() {
	cd "$STAGE$PREFIX"
	rm -f lib/*.la
	mkdir -p develop/lib
	if [ -d include ]; then
		mkdir -p develop/headers && mv include/* develop/headers/ && rmdir include
	fi
	for f in lib/*.so lib/*.a lib/pkgconfig; do
		[ -e "$f" ] || [ -L "$f" ] || continue
		mv "$f" develop/lib/
	done
	for link in develop/lib/*.so; do  # now ../../lib/ from there
		[ -L "$link" ] && ln -sf "../../lib/$(readlink "$link")" "$link"
	done
	sed -i "s|^libdir=.*|libdir=$PREFIX/develop/lib|" develop/lib/pkgconfig/*.pc 2>/dev/null || true
	cd "$SRC"
}

# A licence Haiku does not ship in data/licenses must travel in the package;
# one it ships must not, or the two packages would clash.
add_license() {
	mkdir -p "$STAGE$PREFIX/data/licenses"
	cp "$SRC/$1" "$STAGE$PREFIX/data/licenses/$LICENSE"
}

# Writes .PackageInfo and the package from $STAGE$PREFIX. Provides NAME, a
# cmd: for each command in bin/, an app: for each program in apps/ and the
# libraries; arguments are what it
# requires beyond haiku.
create_package() {
	cd "$STAGE$PREFIX"
	rm -f data/info/dir documentation/info/dir  # each package would claim it
	local provides requires
	provides=$( (ls bin 2>/dev/null || true) \
		| sed -n "/^[a-z][a-z0-9._]*$/s/.*/\tcmd:& = $VERSION/p")
	# lib:libX = its version for each lib/libX.so.<version>, and devel:libX for
	# each develop/lib/libX.so a program links with.
	provides+=$'\n'$( (ls lib 2>/dev/null || true) | sed -n 's/^\(lib[a-z0-9_+]*\)\.so\.\([0-9.]*\)$/\tlib:\1 = \2/p' \
		| sort -t= -k1,1 -u)
	provides+=$'\n'$( (ls develop/lib 2>/dev/null || true) | sed -n "s/^\(lib[a-z0-9_+]*\)\.so$/\tdevel:\1 = $VERSION/p")
	# app:Name for each program in apps/, which tells a store an app from a
	# command or a library: a name has no spaces.
	provides+=$'\n'$( (ls apps 2>/dev/null || true) | tr ' ' '_' | sed -n "/^[A-Za-z0-9_.]*$/s/.*/\tapp:& = $VERSION/p")
	requires=$(printf '\t%s\n' haiku "$@")
	# The C++ runtime it was built with, or a later one: a system with an
	# earlier one, as Haiku R1/beta6 is installed, updates it with this. Its
	# version is the one it provides, which on air/OS its file's name is not.
	local syslibs
	syslibs=$( { package list -i /boot/system/packages/gcc_syslibs-[0-9]*.hpkg 2> /dev/null || true; } \
		| sed -n 's/.*provides: gcc_syslibs = \([^ ]*\).*/\1/p' | head -n 1)
	[ -z "$syslibs" ] || requires+=$'\n\t'"gcc_syslibs >= $syslibs"
	# Each archive's URL, one a line of source, each quoted; Sente's own
	# program's source is its home.
	local source_urls="\"$HOMEPAGE\""
	[ -f "$SOURCE" ] && source_urls=$(cut -d' ' -f1 "$SOURCE" | sed 's/.*/"&"/' | paste -sd' ' -)
	cat > .PackageInfo <<EOF
name			$NAME
version			$VERSION-$REVISION
architecture	$ARCH
summary			"$SUMMARY"
description		"$DESCRIPTION"
packager		"Sente"
vendor			"Sente"
copyrights		{ "$COPYRIGHT" }
licenses		{ "${LICENSE//;/\" \"}" }
urls			{ "$HOMEPAGE" }
source-urls		{ $source_urls }
provides {
	$NAME = $VERSION
$provides
}
requires {
$requires
}
EOF
	local package=$OUT/$NAME-$VERSION-$REVISION-$ARCH.hpkg
	rm -f "$package"
	package create -q -C . "$package"
	ls -l "$package"
	# The stage goes once packaged: mimeset registered its programs with the
	# MIME database, and Haiku would start the staged copy by its signature
	# in place of the installed one while it is there.
	cd "$WORK" && rm -rf "$STAGE"
}
