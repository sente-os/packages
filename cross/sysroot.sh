#!/bin/bash
# The headers and libraries $TARGET's programs are built against, and
# input_server, which its add-ons link with, as /out/sysroot.tar: from the packages of the system's own release image, read
# without starting it, and the few it lacks, all pinned in targets/$TARGET.
. /repo/cross/common.sh
S=$(mktemp -d)
mkdir -p "$S/packages" "$S/boot/system"

stamp "$TARGET's image"
image=$(fetch $IMAGE)
case $image in
*.xz) xz -dkcT0 "$image" > "$S/image" ;;
*) ln -s "$image" "$S/image" ;;
esac
# Haiku's volume is the image's partition of type 0xeb.
offset=$(python3 -I - "$S/image" <<'PY'
import struct, sys
table = open(sys.argv[1], "rb").read(512)[446:510]
entries = [table[i:i + 16] for i in range(0, 64, 16)]
print(next(struct.unpack("<I", e[8:12])[0] * 512 for e in entries if e[4] == 0xEB))
PY
)
bfs() { bfs_shell --start-offset "$offset" "$S/image" <<< "$1"$'\nquit'; }
bfs "ls /myfs/system/packages" > "$S/list" 2>&1
for name in $PACKAGES; do
  file=$(grep -oE "(^| )$name-[^- ]+-[^- ]+-(any|$ARCH)\.hpkg" "$S/list" | tr -d ' ' || true)
  [ -n "$file" ] || { echo "no package $name in the image" >&2; exit 1; }
  bfs "cp /myfs/system/packages/$file :$S/packages/$file" > "$S/log" 2>&1
  [ -s "$S/packages/$file" ] || { cat "$S/log" >&2; exit 1; }
done
while read -r url sum; do
  [ -z "$url" ] || cp "$(fetch "$url" "$sum")" "$S/packages/${url##*/}"
done <<< "$EXTRAS"
for file in "$S"/packages/*.hpkg; do
  echo "${file##*/}"
  package extract -C "$S/boot/system" "$file"
done
if [ -n "${OPENGL:-}" ]; then
  mkdir "$S/opengl" && tar -xf "$(fetch $OPENGL)" -C "$S/opengl" --strip-components 1
  develop=$S/boot/system/develop
  # As Haiku's own mesa_devel has them; GLX's need X11.
  mkdir -p "$develop/headers/GL" "$develop/headers/os/opengl"
  cp "$S"/opengl/include/GL/{gl,glext,glcorearb}.h "$develop/headers/GL/"
  cp -R "$S"/opengl/include/{EGL,GLES,GLES2,GLES3,KHR} "$develop/headers/"
  cp "$S/opengl/include/HGL/OpenGLKit.h" "$develop/headers/os/"
  cp "$S/opengl/include/HGL/opengl/GLView.h" "$develop/headers/os/opengl/"
  for lib in libGL.so.1 libEGL.so.1 libGLESv2.so.2 libOpenGL.so.0 libGLdispatch.so.0; do
    cp -L "$S/boot/system/$OPENGL_LIBRARIES/$lib" "$develop/lib/"
    ln -s "$lib" "$develop/lib/${lib%.so.*}.so"
  done
fi
# The C++ runtime programs are built with, which their packages ask for.
package list -i "$S"/packages/gcc_syslibs-*.hpkg \
  | sed -n 's/.*provides: gcc_syslibs = \([^ ]*\).*/\1/p' | sort -u > "$S/boot/system/lib/gcc_syslibs"
# The system itself, which a program that uses its private classes asks for.
package list -i "$S"/packages/haiku-*.hpkg \
  | sed -n 's/.*provides: haiku = \([^ ]*\).*/\1/p' | sort -u > "$S/boot/system/lib/haiku_version"
[ -s "$S/boot/system/lib/haiku_version" ] || { echo "the image's haiku has no version" >&2; exit 1; }
tar -cf /out/sysroot.tar -C "$S" ./boot/system/{lib,develop,servers/input_server}
stamp done
