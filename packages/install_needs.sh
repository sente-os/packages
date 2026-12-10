#!/bin/bash
# Installs the packages a build needs, which make copied to out/packages in
# the guest's copy of this repository, but for those installed already: an
# installed package keeps its file's name in /boot/system/packages.
set -euo pipefail
cd "$(dirname "$0")/../out/packages"
new=()
for package in *.hpkg; do
	[ -e "$package" ] && [ ! -e "/boot/system/packages/$package" ] && new+=("$PWD/$package")
done
if [ ${#new[@]} -gt 0 ]; then pkgman install -y "${new[@]}"; fi
