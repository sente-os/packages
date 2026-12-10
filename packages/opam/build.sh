#!/bin/bash
NAME=opam VERSION=2.6.1 REVISION=3
SUMMARY="opam, the OCaml package manager"
DESCRIPTION="Installs OCaml packages and their dependencies into switches. Built with \
its vendored dependencies; on Haiku it runs without a sandbox, and uses the system's \
OCaml as its compiler (opam init --compiler=ocaml-system)."
LICENSE="GNU LGPL v2.1" COPYRIGHT="2012-2026 OCamlPro, INRIA"
HOMEPAGE="https://opam.ocaml.org"
. "$(dirname "$0")/../lib.sh"

gnu_build --with-vendored-deps
# What opam calls to fetch, unpack, patch and build packages (curl is the system's).
create_package ocaml cmd:tar cmd:gzip cmd:bzip2 cmd:xz cmd:patch cmd:diff cmd:make
