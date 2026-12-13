#!/bin/bash
# In the system, on its own disk: installs what our apps are built with, the
# system's compiler and tools, ours (out/tools, built here if missing),
# the OCaml libraries (provision/opam) and PDFHummus, for Markdown.
set -eo pipefail
. vm/common.sh
set -u
arch=$(getarch)
step system; uname -a; df -h /boot || df

step packages of the system
case $arch in
# zstd_devel for our OCaml, which links it; zlib_devel as air/OS's.
x86_64) install gcc gcc_syslibs_devel haiku_devel make m4 gzip bzip2 xz_utils patch \
	diffutils unzip pkgconfig cmake devel:libcurl openssl3_devel cmd:nasm devel:libgl \
	zstd_devel zlib_devel ;;
# Its CMake is ours (vm/disk.sh), as air/OS has none.
*) install gcc gcc_syslibs_devel make m4 zlib_devel ;;
esac
# An update of the system itself takes effect only once it starts again:
# vm/disk.sh then runs this again.
if grep -q 'reboot is necessary' /tmp/pkgman.log; then
	echo "the system asks to start again"
	exit 3
fi

# Ours, in the order they need each other: out/tools/list.
mkdir -p out/tools out/packages
for name in $(curl -fsS $host/out/tools/list); do
	step $name
	file=$(curl -fsS $host/out/tools/files | grep -E "^$name-[^-]+-[^-]+-$arch\.hpkg$" || true)
	if [ -n "$file" ]; then
		fetch "tools/$file" "out/tools/$file"
	else
		bash "packages/$name/build.sh"
		file=$(cd ~/src/build/out && ls $name-*-$arch.hpkg)
		cp ~/src/build/out/$file out/tools/
		put "out/tools/$file" "tools/$file"
	fi
	install_file "out/tools/$file"
done

step libraries
if [ ! -d ~/.opam ] && fetch libraries.tar.gz /tmp/libraries.tar.gz; then
	tar -xzf /tmp/libraries.tar.gz -C ~ && rm /tmp/libraries.tar.gz
fi
bash provision/opam.sh

step pdfhummus
eval "$(grep '^NAME=' packages/pdfhummus/build.sh)"
if [ ! -e /boot/system/packages/$NAME-$VERSION-$REVISION-$arch.hpkg ]; then
	bash packages/pdfhummus/build.sh || { tail -n 40 ~/src/build/$NAME/*.log; exit 1; }
	install "$HOME/src/build/out/$NAME-$VERSION-$REVISION-$arch.hpkg"
fi

step clean
rm -rf ~/src ~/.opam/download-cache ~/.opam/default/.opam-switch/build ~/.opam/repo/*.tar.gz /tmp/*.hpkg
df -h /boot || df
