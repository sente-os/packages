#!/bin/bash
# Run on Haiku or air/OS: tests an app, builds its package into out/release,
# installs it and starts it.
set -eo pipefail
. /boot/system/boot/SetupEnvironment
cd "$(dirname "$0")/.."
app=$1
bash provision/opam.sh
(cd "src/$app" && opam exec -- dune test --root .)
bash "packages/$app/build.sh" || { tail -n 60 "$HOME/src/build/$app"/*.log; exit 1; }
package=$(ls "$HOME/src/build/out/$app"-*.hpkg)
cp "$package" out/release/
pkgman install -y "$package"
program=$(ls /boot/system/apps | grep -ix "$app")
"/boot/system/apps/$program" > /tmp/try.log 2>&1 &
pid=$!
sleep 10
if ! kill -0 $pid 2> /dev/null; then
	echo "$program stopped as it started:"; cat /tmp/try.log; exit 1
fi
kill $pid
echo "$program runs"
