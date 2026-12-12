#!/bin/bash
# In the system: builds an app's package into out/result, and the packages of
# others' programs it releases beside it (package/ports), those of its last
# release kept; tries each, and starts the app.
set -eo pipefail
. vm/common.sh
set -u
app=$APP arch=$(getarch)
built=$(curl -fsS $host/out/result.list)
mkdir -p out/result out/packages

for recipe in src/$app/package/ports/*/; do
	[ -d "$recipe" ] || continue
	eval "$(grep '^NAME=' "$recipe/build.sh")"
	file=$NAME-$VERSION-$REVISION-$arch.hpkg
	step $NAME
	if grep -qxF "$file" <<< "$built"; then
		fetch "result/$file" "out/result/$file"
	else
		for needs in "$recipe/needs" "$recipe/needs-$arch"; do
			[ ! -f "$needs" ] || install $(cat "$needs")
		done
		bash "packages/$NAME/build.sh" || { tail -n 60 ~/src/build/$NAME/*.log; exit 1; }
		cp ~/src/build/out/$file out/result/
		put "out/result/$file" "result/$file"
	fi
	install_file "out/result/$file"
done

step $app
bash provision/opam.sh
(cd src/$app && opam exec -- dune test --root .)
bash packages/$app/build.sh || { tail -n 60 ~/src/build/$app/*.log; exit 1; }
file=$(cd ~/src/build/out && ls $app-*-$arch.hpkg)
cp ~/src/build/out/$file out/result/
install_file "out/result/$file"
put "out/result/$file" "result/$file"

program=$(ls /boot/system/apps | grep -ix "$app")
"/boot/system/apps/$program" > /tmp/try.log 2>&1 &
pid=$!
sleep 10
if ! kill -0 $pid 2> /dev/null; then
	echo "$program stopped as it started:"; cat /tmp/try.log; exit 1
fi
kill $pid
echo "$program runs"
