#!/bin/bash
NAME=genesis_plus_gx_libretro VERSION=1.7.4_20261125 REVISION=3
SUMMARY="Genesis Plus GX, the Sega 8 and 16-bit emulator, as a libretro core"
DESCRIPTION="Emulates the Mega Drive (Genesis), Mega CD, Master System, Game Gear \
and SG-1000, for a libretro frontend such as Games. Its licence forbids \
selling it or using it in a commercial product or activity."
LICENSE="Genesis Plus GX" COPYRIGHT="1998-2003 Charles MacDonald, 2007-2026 Eke-Eke"
HOMEPAGE="https://github.com/libretro/Genesis-Plus-GX"
. "$(dirname "$0")/../lib.sh"

# Upstream's libretro build, as HaikuPorts' recipe has it: no patches.
make -f Makefile.libretro -j"$JOBS" > "$WORK/build.log" 2>&1
mkdir -p "$STAGE$PREFIX/add-ons/libretro"
cp genesis_plus_gx_libretro.so "$STAGE$PREFIX/add-ons/libretro/"
add_license LICENSE.txt
create_package
