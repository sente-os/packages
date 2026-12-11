#!/bin/bash
# PDF-Writer, under the name it also goes by: HaikuPorts' pdfwriter is
# another thing, a printer driver.
NAME=pdfhummus VERSION=4.9.2 REVISION=1
SUMMARY="PDFHummus, a library that writes PDF files"
DESCRIPTION="Writes PDF files with text, pictures and links, each font \
trimmed to what is written in it, with its headers and link library for \
development: what Markdown exports a document with."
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

# Linked here, so that what it carries is its own alone: a program's other
# libraries have another libpng and FreeType.
SO=libPDFWriter.so.4
mkdir -p "$STAGE$PREFIX/lib" "$STAGE$PREFIX/develop/lib" \
	"$STAGE$PREFIX/develop/headers/PDFWriter/freetype"
carried=$(find build -name 'lib*.a' ! -name libPDFWriter.a)
g++ -shared -Wl,-soname,$SO -o "$STAGE$PREFIX/lib/$SO.9.2" \
	-Wl,--whole-archive build/PDFWriter/libPDFWriter.a -Wl,--no-whole-archive $carried \
	-Wl,--exclude-libs,"$(for a in $carried; do basename "$a"; done | paste -sd: -)" \
	>> "$WORK/build.log" 2>&1
ln -s $SO.9.2 "$STAGE$PREFIX/lib/$SO"
ln -s ../../lib/$SO "$STAGE$PREFIX/develop/lib/libPDFWriter.so"
cp PDFWriter/*.h "$STAGE$PREFIX/develop/headers/PDFWriter/"
cp -R FreeType/include/. "$STAGE$PREFIX/develop/headers/PDFWriter/freetype/"

create_package
