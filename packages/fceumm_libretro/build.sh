#!/bin/bash
NAME=fceumm_libretro VERSION=20261122 REVISION=1
SUMMARY="FCEUmm, the NES emulator, as a libretro core"
DESCRIPTION="Emulates the NES, the Famicom and their clones, such as the Dendy, \
for a libretro frontend such as Games."
LICENSE="GNU GPL v2" COPYRIGHT="Xodnizel, CaH4e3, the FCEU and libretro teams"
HOMEPAGE="https://github.com/libretro/libretro-fceumm"
. "$(dirname "$0")/../lib.sh"

# Upstream's libretro build, as HaikuPorts' recipe has it: no patches.
make -f Makefile.libretro -j"$JOBS" > "$WORK/build.log" 2>&1
mkdir -p "$STAGE$PREFIX/add-ons/libretro"
cp fceumm_libretro.so "$STAGE$PREFIX/add-ons/libretro/"
create_package
