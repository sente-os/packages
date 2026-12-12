#!/bin/bash
# PDF-Writer, under the name it also goes by: HaikuPorts' pdfwriter is
# another thing, a printer driver.
NAME=pdfhummus VERSION=4.9.2 REVISION=2
SUMMARY="PDFHummus, a library that writes PDF files"
DESCRIPTION="Writes PDF files with text, pictures and links, each font \
trimmed to what is written in it: its headers and static library, which \
Markdown is linked with to export a document."
LICENSE="Apache v2" COPYRIGHT="2011-2026 Gal Kahana"
HOMEPAGE="https://github.com/galkahana/PDF-Writer"
. "$(dirname "$0")/../lib.sh"

# On the FreeType, libpng, libjpeg and zlib it carries, as air/OS has no
# headers of the first three. Without encryption and TIFF, which the system's
# translators read.
#
# Haiku has no byteswap.h, and its own swaps serve.
sed -i '/<byteswap\.h>/d' LibAesgm/brg_endian.h
cmake -B build -S . -DCMAKE_BUILD_TYPE=Release -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
	-DPDFHUMMUS_NO_OPENSSL=TRUE -DPDFHUMMUS_NO_TIFF=TRUE > "$WORK/configure.log" 2>&1
make -C build -j"$JOBS" PDFWriter > "$WORK/build.log" 2>&1

# One static library, of it and what it carries, which a program links into
# itself: it is in the disks the apps are built in, never published.
mkdir -p "$STAGE$PREFIX/develop/lib" "$STAGE$PREFIX/develop/headers/PDFWriter/freetype"
{
	echo "create $STAGE$PREFIX/develop/lib/libPDFWriter.a"
	for a in build/PDFWriter/libPDFWriter.a $(find build -name 'lib*.a' ! -name libPDFWriter.a); do
		echo "addlib $a"
	done
	echo save
	echo end
} | ar -M >> "$WORK/build.log" 2>&1
cp PDFWriter/*.h "$STAGE$PREFIX/develop/headers/PDFWriter/"
cp -R FreeType/include/. "$STAGE$PREFIX/develop/headers/PDFWriter/freetype/"

create_package
