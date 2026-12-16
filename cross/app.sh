#!/bin/bash
# An app's package for $TARGET, built on Linux: app.sh <app>, by its recipe,
# package/build.sh, with packages/cross.sh, to which the exports below are.
# Its source is src/<app>, as its repository has it. app.sh <app>/<port> builds
# a port of the app's instead, package/ports/<port>: another's program or
# library, whose release its file source names. What a recipe needs of the
# ports beside it, by its file needs, is built first.
. /repo/cross/common.sh
use_sysroot
app=${1%%/*}
R=/build
W=$HOME/src/build
mkdir -p $R/src "$HOME" /out/packages
cp -R /repo/packages $R/packages
ports=/repo/src/$app/package/ports

export TARGET TRIPLE ARCH JOBS WORKSPACE=$L BUILD_FOLDER=_build-$TARGET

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

port() { # <name>
	local url sum folder archive
	needed "$ports/$1"
	cp -R "$ports/$1" "$R/packages/$1"
	# Each archive's address, its SHA-256 and, but for the first, the folder
	# of the port's source it is unpacked in.
	while read -r url sum folder; do
		archive=$(fetch "$url" "$sum")
		mkdir -p "$R/src/$1/$folder"
		tar -xf "$archive" -C "$R/src/$1/$folder" --strip-components 1
	done < "$ports/$1/source"
	recipe "$1"
}

if [ "$app" != "$1" ]; then
	name=${1#*/}
	port "$name"
else
	name=$app
	needed "/repo/src/$app/package"
	cp -R "/repo/src/$app" "$R/src/$app"
	cp -R "/repo/src/$app/package" "$R/packages/$app"
	recipe "$app"
fi
eval "$(grep -m1 '^NAME=' "$R/packages/$name/build.sh")"
cp "$W/out/$NAME-$VERSION-$REVISION-$ARCH.hpkg" /out/packages/
stamp done
