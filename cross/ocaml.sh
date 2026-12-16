#!/bin/bash
# OCaml for Haiku on $ARCH, run on Linux, into /work/ocaml:
#   linux/    the same OCaml for Linux, which builds the others and runs what
#             runs in a build; built once for them all
#   $ARCH/    the cross-compiler: bin/ocamlopt.opt
# Then the program try/compiler.ml, to run in the system.
. /repo/cross/common.sh
use_sysroot
H=$O/$ARCH
rm -rf $H && mkdir -p $O

B=$(mktemp -d)
source=$(source_of ocaml)
source_tree() { # <folder>: OCaml's source with our patch
  mkdir "$B/$1" && tar -xf "$source" -C "$B/$1" --strip-components 1 && cd "$B/$1"
  patch -s -p1 < /repo/patches/ocaml-"$(head -1 VERSION)"-haiku-native.patch
}
step() { # <name> <command>...: its output in /work/ocaml/<name>.log
  local log=$O/$1.log; shift
  stamp "$*"
  "$@" > "$log" 2>&1 || { tail -40 "$log"; exit 1; }
}

# Linux's is the source's and our patch's: built again when either changes.
source_tree linux
want=$(cat VERSION /repo/patches/ocaml-"$(head -1 VERSION)"-haiku-native.patch | sha256sum)
if [ "$(cat $O/linux/built-from 2>/dev/null)" != "$want" ]; then
  rm -rf $O/linux
  step linux-configure ./configure --prefix=$O/linux --disable-ocamldoc --disable-ocamltest
  step linux-build make -j"$JOBS"
  step linux-install make install
  echo "$want" > $O/linux/built-from
fi

# The target's C compiler by its bare name and the sysroot: what OCaml keeps
# in its configuration is what an app's build calls. The threads' flags are
# those Haiku's own build finds, given because configure's search for them goes
# by the machine it runs on, and asks of Haiku what Linux alone does.
source_tree $ARCH
step $ARCH-configure ./configure --prefix=$H --target=$TRIPLE \
  --disable-ocamldoc --disable-ocamltest TARGET_LIBDIR=/boot/system/lib/ocaml \
  CC="$TRIPLE-gcc --sysroot=/sysroot" PTHREAD_CFLAGS=-pthread PTHREAD_LIBS=-lpthread
step $ARCH-build make crossopt -j"$JOBS"
step $ARCH-install make installcross
rm -rf "$B"

stamp "the program to try"
D=$(mktemp -d) && cp /repo/cross/try/compiler.ml "$D" && cd "$D"
$H/bin/ocamlopt.opt -I +unix -I +threads unix.cmxa threads.cmxa compiler.ml -o compiler-try
$TRIPLE-readelf -h -d compiler-try | grep -E 'Machine|NEEDED'
cp compiler-try /out/
stamp done
