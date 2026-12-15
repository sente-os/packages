#!/bin/bash
# PDFHummus, a static library Markdown links into itself, as
# /out/pdfhummus.tar, which use_sysroot lays over the target's own.
. /repo/cross/common.sh
use_sysroot
S=$(mktemp -d) D=$(mktemp -d)
tar -xf "$(source_of pdfhummus)" -C "$S" --strip-components 1
cd "$S"
# Haiku has no byteswap.h, and its own swaps serve.
sed -i '/<byteswap\.h>/d' LibAesgm/brg_endian.h
# Its libpng looks at the machine it is built on for the one it is built for.
sed -i 's/CMAKE_HOST_SYSTEM_PROCESSOR/CMAKE_SYSTEM_PROCESSOR/g' LibPng/CMakeLists.txt
stamp pdfhummus
# On the FreeType, libpng, libjpeg and zlib it carries, as air/OS has no
# headers of the first three; without encryption and TIFF, which the system's
# translators read.
{
	cmake -B build -S . -DCMAKE_SYSTEM_NAME=Haiku -DCMAKE_SYSTEM_PROCESSOR="${TRIPLE%%-*}" \
		-DCMAKE_SYSROOT=/sysroot -DCMAKE_C_COMPILER="$TRIPLE-gcc" -DCMAKE_CXX_COMPILER="$TRIPLE-g++" \
		-DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER \
		-DCMAKE_BUILD_TYPE=Release -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
		-DPDFHUMMUS_NO_OPENSSL=TRUE -DPDFHUMMUS_NO_TIFF=TRUE
	make -C build -j"$JOBS" PDFWriter
} > log 2>&1 || { tail -40 log; exit 1; }
# One library, of it and what it carries.
mkdir -p "$D/boot/system/develop/lib" "$D/boot/system/develop/headers/PDFWriter/freetype"
{
	echo "create $D/boot/system/develop/lib/libPDFWriter.a"
	for a in build/PDFWriter/libPDFWriter.a $(find build -name 'lib*.a' ! -name libPDFWriter.a); do
		echo "addlib $a"
	done
	printf 'save\nend\n'
} | "$TRIPLE-ar" -M
cp PDFWriter/*.h "$D/boot/system/develop/headers/PDFWriter/"
cp -R FreeType/include/. "$D/boot/system/develop/headers/PDFWriter/freetype/"
tar -cf /out/pdfhummus.tar -C "$D" .
stamp done
