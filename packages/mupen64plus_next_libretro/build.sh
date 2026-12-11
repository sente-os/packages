#!/bin/bash
NAME=mupen64plus_next_libretro VERSION=20261124 REVISION=1
SUMMARY="Mupen64Plus-Next, the Nintendo 64 emulator, as a libretro core"
DESCRIPTION="Emulates the Nintendo 64 for a libretro frontend such as Games, \
its pictures drawn with OpenGL by a graphics chip, or by the processor."
LICENSE="GNU GPL v2" COPYRIGHT="Hacktarux, richard42g, the Mupen64Plus and libretro teams"
HOMEPAGE="https://github.com/libretro/mupen64plus-libretro-nx"
. "$(dirname "$0")/../lib.sh"

# Our patch: a lock never set up, which Haiku stops a program for; and the
# recompiler of the RSP, whose gigabyte of address space is not to be had.
# In a Git checkout, git apply skips every file of a patch and says nothing,
# unless it cannot see the checkout.
GIT_CEILING_DIRECTORIES=$REPO/src git apply "$REPO/patches/mupen64plus_next_libretro-$VERSION-haiku.patch"

# LLE, Angrylion and ParaLLEl's RSP are what draws without a graphics chip.
case $ARCH in
arm64) target=(ARCH=aarch64 WITH_DYNAREC=aarch64 FORCE_GLES3=1) ;;
x86_64) target=(ARCH=x86_64 WITH_DYNAREC=x86_64) ;;  # Haiku has no OpenGL ES
esac
make -j"$JOBS" platform=unix "${target[@]}" LLE=1 HAVE_THR_AL=1 HAVE_PARALLEL_RSP=1 \
	CC=gcc CXX=g++ > "$WORK/build.log" 2>&1
mkdir -p "$STAGE$PREFIX/add-ons/libretro"
cp mupen64plus_next_libretro.so "$STAGE$PREFIX/add-ons/libretro/"
if [ "$ARCH" = x86_64 ]; then create_package lib:libgl; else create_package; fi
