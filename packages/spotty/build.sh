#!/bin/bash
NAME=spotty VERSION=0.1 REVISION=37
SUMMARY="Spotty, which finds programs, games and files from Alt+Space"
DESCRIPTION="A palette, as Spotlight's is, over every window and workspace: \
Alt+Space anywhere, or its icon in Deskbar's tray, shows it; it finds \
programs, games and your files by name as you type, and Enter opens the \
one selected."
LICENSE="MIT" COPYRIGHT="2026 Sente"
HOMEPAGE="https://getsente.io"
. "$(dirname "$0")/../lib.sh"

# The repository's OCaml project spotty/, built in the guest's
# switch as make apps builds them; the program needs nothing at run time
# beyond the system's libraries.
ocaml_libraries
opam exec -- dune build --profile release spotty/bin/spotty.exe > "$WORK/build.log" 2>&1
APP=$STAGE$PREFIX/apps/Spotty
mkdir -p "$(dirname "$APP")"
cp _build/default/spotty/bin/spotty.exe "$APP"
chmod 755 "$APP"
rc -o "$WORK/Spotty.rsrc" "$REPO/packages/spotty/Spotty.rdef" \
	"$REPO/packages/spotty/Icon.rdef"
xres -o "$APP" "$WORK/Spotty.rsrc"
mimeset -f "$APP"

# Its key: an input_server filter, linked against input_server itself, as
# Haiku's own filters are, which takes BInputServerFilter from it.
# input_server watches its add-on folders and loads a filter as it appears,
# so the key works once the package is installed, with no restart.
FILTER=$STAGE$PREFIX/add-ons/input_server/filters/spotty
mkdir -p "$(dirname "$FILTER")"
g++ -O2 -shared -fPIC -Wall -Werror \
	-I/boot/system/develop/headers/os/add-ons/input_server \
	-o "$FILTER" "$REPO/packages/spotty/SpottyFilter.cpp" \
	/boot/system/servers/input_server -lbe > "$WORK/filter.log" 2>&1

# Its item in Deskbar's tray, an add-on Deskbar loads, which Spotty adds as
# it starts; and the job that starts it, in the background, at login.
mkdir -p "$STAGE$PREFIX/data/Spotty"
g++ -O2 -shared -fPIC -Wall -Werror -o "$STAGE$PREFIX/data/Spotty/Deskbar item" \
	"$REPO/packages/spotty/SpottyDeskbar.cpp" -lbe > "$WORK/deskbar.log" 2>&1
mkdir -p "$STAGE$PREFIX/data/user_launch"
cp "$REPO/packages/spotty/spotty.launch" "$STAGE$PREFIX/data/user_launch/spotty"

# In Deskbar's menu too, where a program is looked for: chosen there, it
# shows the palette as Alt+Space does.
MENU=$STAGE$PREFIX/data/deskbar/menu/Applications
mkdir -p "$MENU"
ln -s ../../../../apps/Spotty "$MENU/Spotty"
create_package
