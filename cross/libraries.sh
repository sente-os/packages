#!/bin/bash
# After the cross-compiler: the OCaml libraries our apps share, as one Dune
# workspace in /work/libraries, which Dune builds for Haiku and, for
# what runs in a build, for Linux:
#   vendor/<name>/  each library's source, as the file sources pins it, with
#                   our patches of opam/
#   dune-workspace  the context the two are built in
# Then the program try/libraries.ml, to run in the system.
. /repo/cross/common.sh
use_sysroot
[ -x $O/$ARCH/bin/ocamlopt.opt ] || { echo "No cross-compiler: run the step ocaml." >&2; exit 1; }

unpack() { # <name> <folder>
  mkdir -p "$2"
  tar -xf "$(source_of "$1")" -C "$2" --strip-components 1
}

stamp dune
B=$(mktemp -d)
unpack dune "$B"
(cd "$B" && ocaml boot/bootstrap.ml -j "$JOBS" && cp _boot/dune.exe $O/linux/bin/dune) > $O/dune.log 2>&1 \
  || { tail -40 $O/dune.log; exit 1; }

# findlib's configuration, where Dune looks up a toolchain by its name: its
# libraries, the compiler's own alone, and ocamlc, beside which it finds the
# other tools. Without the plain ocamlc it takes Linux's for an empty name.
cat > $OCAMLFIND_CONF <<CONF
path="$O/linux/lib/ocaml"
path(haiku)="$O/$ARCH/lib/ocaml"
ocamlc="$O/linux/bin/ocamlc"
ocamlc(haiku)="$O/$ARCH/bin/ocamlc"
CONF

stamp libraries
rm -rf $L/vendor $L/try && mkdir -p $L/vendor
for name in $(cut -d' ' -f1 /repo/cross/sources); do
  case $name in
  ocaml | dune | pdfhummus | gmp) ;;
  *) unpack "$name" "$L/vendor/$name" ;;
  esac
done
# What some libraries run as they are built is part of Dune's own source. Dune
# builds it for Haiku as well, since eio keeps the program beside its headers.
mkdir $L/vendor/dune-configurator
cp -R "$B/otherlibs/configurator/src" $L/vendor/dune-configurator/
printf '(lang dune 3.25)\n(package (name dune-configurator))\n' > $L/vendor/dune-configurator/dune-project
rm -rf "$B"
# A patch is a package's, and eio's and mirage-crypto's sources hold several.
for patch in /repo/opam/packages/*/*/files/haiku.patch; do
  name=$(echo "$patch" | cut -d/ -f5); name=${name%%_posix} name=${name%%-rng}
  [ ! -d "$L/vendor/$name" ] || patch -s -p1 -d "$L/vendor/$name" < "$patch"
done
# psq names seq and fpath result, both long in the standard library.
sed -i '/(libraries seq)/d' $L/vendor/psq/src/dune
sed -i 's/(libraries astring result)/(libraries astring)/' $L/vendor/fpath/src/dune
# zipc has no Dune port; its own build is this.
printf '(lang dune 3.19)\n(package (name zipc))\n' > $L/vendor/zipc/dune-project
rm -f $L/vendor/zipc/opam
echo '(library (public_name zipc) (wrapped false))' > $L/vendor/zipc/src/dune
# zarith's build tries the machine it runs on for GMP, which is ours: gmp.sh.
cat > $L/vendor/zarith/dune <<DUNE
(library
 (public_name zarith)
 (wrapped false)
 (modules z q big_int_Z zarith_version)
 (foreign_stubs (language c) (names caml_z) (flags :standard -DHAS_GMP))
 (c_library_flags -lgmp))
(rule (write-file zarith_version.ml "let version = \"%{version:zarith}\""))
DUNE
echo '(vendored_dirs vendor)' > $L/dune
echo '(lang dune 3.19)' | tee $L/dune-project > $L/dune-workspace
echo '(context (default (targets native haiku)))' >> $L/dune-workspace
# gcc's shared library for what needs it, as Haiku's own gcc links: common.sh.
echo '(env (_ (link_flags (-cclib -Wl,--push-state,--as-needed,-lgcc_s,--pop-state))))' >> $L/dune-workspace

# Dune does not see the system's headers change, in /sysroot: what was built
# against another image's is not kept.
built=_build-$TARGET
system=$(cat "/repo/cross/targets/$TARGET" /repo/cross/sysroot.sh | sha256sum)
if [ "$(cat "$L/$built.system" 2> /dev/null)" != "$system" ]; then
  rm -rf "${L:?}/$built"
  echo "$system" > "$L/$built.system"
fi

stamp "the program to try"
mkdir $L/try && cp /repo/cross/try/libraries.ml $L/try/try.ml && cp /repo/cross/try/dune $L/try/
(cd $L && dune build --root . --build-dir $built -j "$JOBS" $built/default.haiku/try/try.exe) > $O/libs.log 2>&1 \
  || { head -80 $O/libs.log; exit 1; }
$TRIPLE-readelf -h -d $L/$built/default.haiku/try/try.exe | grep -E 'Machine|NEEDED'
cp -f $L/$built/default.haiku/try/try.exe /out/libraries-try
stamp done
