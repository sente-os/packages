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

# A program's signature, flags and icons, as its attributes, and its entry in the
# package's MIME database, as Haiku's own packages have one for each of theirs:
# it is started by its signature through it. mimeset does so only for a file its
# own database tells is a program. Here that is one rule, Haiku's for ELF
# (src/data/mime_db/application/x-vnd.be-elfexecutable): with none it calls
# each program plain data, writes nothing else and succeeds.
register() { # <program>
	local known=$WORK/mime_db entries=$STAGE$PREFIX/data/mime_db elf
	elf=$known/application/x-vnd.be-elfexecutable
	if [ ! -d "$elf" ]; then
		mkdir -p "$elf"
		addattr -t string META:TYPE application/x-vnd.Be-elfexecutable "$elf"
		addattr -t string META:SNIFF_RULE '0.90 (0x7f454c46)' "$elf"
	fi
	mkdir -p "$entries"
	mimeset -f --mimedb "$known" "$1"
	mimeset -f --apps --mimedb "$entries" --mimedb "$known" "$1"
}

# A port's own build, by its configure, makefile or CMake, with the
# cross-compilers.
configure() { # <option>...
	./configure --host="$TRIPLE" CC="$TRIPLE-gcc --sysroot=/sysroot" \
		CXX="$TRIPLE-g++ --sysroot=/sysroot" "$@"
}
make() {
	command make "$@" CC="$TRIPLE-gcc --sysroot=/sysroot" \
		CXX="$TRIPLE-g++ --sysroot=/sysroot -lgcc_s" AR="$TRIPLE-ar"
}
cmake() {
	case " $* " in *" -S "*) ;; *) command cmake "$@"; return ;; esac
	command cmake -DCMAKE_SYSTEM_NAME=Haiku -DCMAKE_SYSTEM_PROCESSOR="${TRIPLE%%-*}" \
		-DCMAKE_SYSROOT=/sysroot -DCMAKE_C_COMPILER="$TRIPLE-gcc" \
		-DCMAKE_CXX_COMPILER="$TRIPLE-g++" \
		-DCMAKE_CXX_STANDARD_LIBRARIES=-lgcc_s -DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER \
		-DCMAKE_PREFIX_PATH=/boot/system/develop "$@"
}
strip() { "$TRIPLE-strip" "$@"; }

# For a tool that a port builds and runs as it is built.
linux_cmake() { command cmake "$@"; }
