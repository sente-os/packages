#!/bin/bash
# Fetches a package's release, checked by its SHA-256, into src/.
set -euo pipefail
cd "$(dirname "$0")/.."
for name in "$@"; do
	read -r url sum < "packages/$name/source"
	mkdir -p "src/$name"
	curl -fsSL -o "src/$name.archive" "$url"
	echo "$sum  src/$name.archive" | sha256sum -c --quiet
	tar -xf "src/$name.archive" -C "src/$name" --strip-components=1
	rm "src/$name.archive"
done
