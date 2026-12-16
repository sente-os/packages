# How lib.sh builds on Linux for $TARGET: with the cross-compilers, the
# libraries' workspace and Haiku's tools for Linux: cross/app.sh has their places
# in its environment.

# Builds an OCaml program of the app in the current folder, in the libraries'
# workspace, and prints where.
build_ocaml() { # <program>, as dune names it
	local app=$WORKSPACE/apps/$NAME built=$BUILD_FOLDER/default.haiku/apps/$NAME/$1
	rm -rf "$WORKSPACE/apps" && mkdir -p "$WORKSPACE/apps" && cp -R . "$app"
	(cd "$WORKSPACE" && dune build --root . --build-dir "$BUILD_FOLDER" -j "$JOBS" \
		--profile release "$built") > "$WORK/build.log" 2>&1
	echo "$WORKSPACE/$built"
}

# gcc's shared library too, as Haiku's own g++ links it.
cxx() { "$TRIPLE-g++" --sysroot=/sysroot "$@" -lgcc_s; }

# It asks for a MIME database, and needs nothing of it for a program.
mimeset() { mkdir -p "$WORK/mime_db" && command mimeset --mimedb "$WORK/mime_db" "$@"; }
