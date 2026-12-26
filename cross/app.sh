#!/bin/bash
# An app's package for $TARGET, built on Linux: app.sh <app>, by its recipe,
# package/build.sh, with packages/cross.sh, to which the exports below are.
# Its source is src/<app>, as its repository has it, or, of another's app that
# we bring to Haiku, the release its file package/source names. app.sh
# <app>/<port> builds a port of the app's instead, package/ports/<port>:
# another's program or library, whose release its file source names. What a
# recipe needs of the ports beside it, by its file needs, is built first.
#
# An app's own test of itself installed, test/installed/test_installed.ml, is
# built for $TARGET too, as /out/tests/<app>, for vm/run.sh.
. /repo/cross/common.sh
use_sysroot
app=${1%%/*}
R=/build
W=$HOME/src/build
mkdir -p $R/src "$HOME" /out/packages /out/tests
cp -R /repo/packages $R/packages
ports=/repo/src/$app/package/ports

export TARGET TRIPLE ARCH REPOSITORY JOBS WORKSPACE=$L BUILD_FOLDER=_build-$TARGET

recipe() { # <name>: its package, by packages/<name>/build.sh
	stamp "$1"
	bash "$R/packages/$1/build.sh" \
		|| { for log in "$W/$1"/*.log; do echo "== $log"; tail -60 "$log"; done; exit 1; }
}

needed() { # <recipe's folder>: builds the ports it needs, and lays them in the sysroot
	local name
	[ -f "$1/needs" ] || return 0
	for name in $(cat "$1/needs"); do
		[ ! -d "$ports/$name" ] || [ -d "$R/packages/$name" ] || {
			port "$name"
			cp -R "$W/$name/stage/boot/system/." /sysroot/boot/system/
		}
	done
}

unpack() { # <name> <its file source>: lays the source it names in src/<name>
	local url sum folder archive unpacked top
	# Each archive's address, its SHA-256 and, but for the first, the folder
	# of that source it is unpacked in.
	while read -r url sum folder; do
		archive=$(fetch "$url" "$sum")
		unpacked=$(mktemp -d)
		case $archive in
		*.zip) unzip -q "$archive" -d "$unpacked" ;;
		*) tar -xf "$archive" -C "$unpacked" ;;
		esac
		# Most hold one folder, whose contents are the source; some, the source.
		top=("$unpacked"/*)
		[ ${#top[@]} = 1 ] && [ -d "${top[0]}" ] || top=("$unpacked")
		mkdir -p "$R/src/$1/$folder"
		cp -R "${top[0]}/." "$R/src/$1/$folder/"
	done < "$2"
}

port() { # <name>
	needed "$ports/$1"
	cp -R "$ports/$1" "$R/packages/$1"
	unpack "$1" "$ports/$1/source"
	recipe "$1"
}

if [ "$app" != "$1" ]; then
	name=${1#*/}
	port "$name"
else
	name=$app
	needed "/repo/src/$app/package"
	if [ -f "/repo/src/$app/package/source" ]; then
		unpack "$app" "/repo/src/$app/package/source"
	else
		cp -R "/repo/src/$app" "$R/src/$app"
	fi
	cp -R "/repo/src/$app/package" "$R/packages/$app"
	recipe "$app"
fi
eval "$(grep -m1 '^NAME=' "$R/packages/$name/build.sh")"
cp "$W/out/$NAME-$VERSION-$REVISION-$ARCH.hpkg" /out/packages/
[ "$app" != "$1" ] || rm -f "/out/tests/$app"
if [ "$app" = "$1" ] && [ -f "$R/src/$app/test/installed/test_installed.ml" ]; then
	stamp "its test"
	WORK=$W/$NAME
	. $R/packages/cross.sh
	cd "$R/src/$app"
	test=$(build_ocaml test/installed/test_installed.exe) || { tail -60 "$WORK/build.log"; exit 1; }
	cp "$test" "/out/tests/$app"
fi
stamp done
