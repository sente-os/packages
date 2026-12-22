# What every packages/<name>/build.sh shares. A build.sh sets NAME, VERSION,
# REVISION, SUMMARY, DESCRIPTION, LICENSE (several apart by ";"), COPYRIGHT,
# whose holders Bento says made it, and HOMEPAGE, its addresses apart by
# spaces, the first its source's, which HaikuDepot links its maker to; sources
# this, builds into $STAGE$PREFIX, and ends with create_package. What the store
# shows beyond these, its title and categories among it, is the registry's.
#
# Runs on Linux, in the container cross/run.sh starts, from a copy of this
# repository: the app is in src/<name>, its recipe in packages/<name>, and the
# package lands in ~/src/build/out. cross.sh says how to build; a build.sh says
# what.
set -Eeuo pipefail  # -E: the ERR trap below fires in functions too
shopt -s inherit_errexit  # and a failure in a $( ) ends the build
trap 'echo "$NAME: failed at ${BASH_SOURCE[0]##*/}:$LINENO: $BASH_COMMAND" >&2' ERR

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
SRC=$REPO/src/$NAME
WORK=$HOME/src/build/$NAME
STAGE=$WORK/stage
OUT=$HOME/src/build/out
PREFIX=/boot/system  # where Haiku mounts a system package's contents

. "$REPO/packages/cross.sh"

rm -rf "$WORK" && mkdir -p "$STAGE" "$OUT"
cd "$SRC"

# An OCaml program of the app's, installed: ocaml_program bin/cally.exe
# apps/Cally Cally.rdef Icon.rdef, with its resources.
ocaml_program() { # <program> <its place> <resources>...
	local program=$STAGE$PREFIX/$2 built
	built=$(build_ocaml "$1")
	mkdir -p "$(dirname "$program")"
	cp "$built" "$program"
	chmod 755 "$program"
	[ $# -lt 3 ] || add_resources "$program" "${@:3}"
}

# A program in C++, of a folder of the recipe's, with its resources.
cxx_program() { # <folder> <its place> <resources> <argument of g++>...
	local program=$STAGE$PREFIX/$2
	mkdir -p "$(dirname "$program")"
	(cd "$REPO/packages/$NAME/$1" && cxx -O2 -Wall -o "$program" "${@:4}") \
		> "$WORK/$(basename "$2").log" 2>&1
	add_resources "$program" "$1/$3"
}

# An app in Deskbar's menu.
deskbar_menu() { # <its name in apps/>
	local menu=$STAGE$PREFIX/data/deskbar/menu/Applications
	mkdir -p "$menu"
	ln -s "../../../../apps/$1" "$menu/$1"
}

# How Games starts the game this package plays: run.toml, beside the recipe,
# where Games reads it, so that the game plays with no store.
games_run() {
	mkdir -p "$STAGE$PREFIX/data/Games/games"
	cp "$REPO/packages/$NAME/run.toml" "$STAGE$PREFIX/data/Games/games/$NAME.toml"
}

# A program's resources, of the recipe's folder, and the attributes they give.
add_resources() { # <program> <resources>...
	local rsrc=$WORK/$(basename "$1").rsrc
	(cd "$REPO/packages/$NAME" && rc -o "$rsrc" "${@:2}")
	xres -o "$1" "$rsrc"
	register "$1"
	programs=$((${programs:-0} + 1))
}

# An add-on in C++, of the recipe's folder, that a program of the system loads.
cxx_addon() { # <its place> <argument of g++>...
	local addon=$STAGE$PREFIX/$1
	mkdir -p "$(dirname "$addon")"
	(cd "$REPO/packages/$NAME" && cxx -O2 -shared -fPIC -Wall -Werror -o "$addon" "${@:2}") \
		> "$WORK/$(basename "$1").log" 2>&1
}

# A library of a port's, by its CMake, for what is linked with it.
cmake_library() { # <option of cmake>...
	cmake -S . -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=$PREFIX \
		-DCMAKE_INSTALL_LIBDIR=develop/lib -DCMAKE_INSTALL_INCLUDEDIR=develop/headers \
		-DCMAKE_INSTALL_DATAROOTDIR=data "$@" > "$WORK/configure.log" 2>&1
	cmake --build build -j "$JOBS" > "$WORK/build.log" 2>&1
	DESTDIR=$STAGE cmake --install build > "$WORK/install.log" 2>&1
}

# A port's licence Haiku does not have, of its source, as LICENSE names it.
add_license() { # <file>
	mkdir -p "$STAGE$PREFIX/data/licenses"
	cp "$SRC/$1" "$STAGE$PREFIX/data/licenses/$LICENSE"
}

# Writes .PackageInfo and the package from $STAGE$PREFIX. It provides NAME and
# an app: for each program in apps/; arguments are what it requires beyond
# haiku and gcc's libraries.
create_package() {
	cd "$STAGE$PREFIX"
	local provides requires urls source_urls
	urls=$(printf '"%s" ' $HOMEPAGE)
	source_urls=$(printf '"%s"' "${HOMEPAGE%% *}")
	# A port's are its archives', each named in its recipe.
	[ ! -f "$REPO/packages/$NAME/source" ] \
		|| source_urls=$(cut -d' ' -f1 "$REPO/packages/$NAME/source" | sed 's/.*/"&"/' | paste -sd' ' -)
	# app:Name for each program in apps/, which tells a store an app from a
	# command or a library: a name has no spaces.
	provides=$( (ls apps 2>/dev/null || true) | tr ' ' '_' | sed -n "/^[A-Za-z0-9_.]*$/s/.*/\tapp:& = $VERSION/p")
	requires=$(printf '\t%s\n' haiku "gcc_syslibs >= $(cat $PREFIX/lib/gcc_syslibs)" "$@")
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
urls			{ ${urls% } }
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
	# mimeset may write nothing and succeed (cross.sh), and a program is then one
	# no icon shows and nothing starts.
	local listed signed entries
	listed=$(package list -a "$package")
	signed=$(grep -c '<BEOS:APP_SIG ' <<< "$listed" || true)
	entries=$(grep -c '<META:PREF_APP ' <<< "$listed" || true)
	[ "$signed" = "${programs:-0}" ] && [ "$entries" -ge "${programs:-0}" ] \
		|| { echo "$NAME: of its ${programs:-0} programs, $signed have their signature and $entries an entry in the MIME database" >&2; exit 1; }
}
