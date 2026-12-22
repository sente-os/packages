# packages

The packages of Sente's apps, for [Haiku](https://www.haiku-os.org), at [pkg.getsente.io](https://pkg.getsente.io),
and the toolchain the apps are built with.

An app's package is built in its own repository, which releases it, by the
workflows here. `registry/` is what the store has: a release publishes itself,
by a pull request the App sente-registry opens here (`scripts/publish.sh`),
which merges once its checks pass. An app's `release.yml` passes its secrets on
(`secrets: inherit`), the App's key among them.

What the store has of an app is in `registry/<app>/`:

| File | Is | Changed by |
|---|---|---|
| `release` | the release pkgman installs, its packages' addresses and SHA-256 | each release |
| `app.json` | its title, if not its package's name, its summary, description and categories, from its `package/build.sh` | each release |
| `icon.hvif` | its icon, from its `package/pictures/`; the store refuses an app without one | each release |
| `screenshot-1.png`, `-2`, ... | its window on the desktop, 16:10; the first heads its page in Bento | a pull request here |

So a new screenshot needs no release of the app: replace the picture, once the
version it shows is released. An app with no `release` yet is not in the store.
Each change here publishes pkg.getsente.io again, with the packages and, in the
files HaikuDepot reads from Haiku's depot server, the rest (`store/depot.py`),
so that Bento reads ours as it reads Haiku's.

An app's version is semantic, `0.2.0`, the `VERSION` in its
`package/build.sh`; its tag and release are named for it alone, and its
packages `<app>-0.2.0-<revision>`. Its `CHANGES.md` has an entry for each
release, as Hypha's libraries' do, written as the release's notes:

```markdown
## 0.2.0 (2026-12-20)

A sentence saying what the release is.

### New

- One line for each change a user meets, wrapped as it likes.

### Fixed

- ...
```

A change a user meets adds its line there in the same commit, under
`## Unreleased` until the version is set. The release itself is made by hand,
*Release <App>* in the app's Actions.

Another's app that we bring to Haiku, as Resonant Grand is, is an app with a
repository of its own, whose `package/source` names its author's release, as a
port's does, in place of a source of ours. Its version is its author's, so its
tag and its entry in `CHANGES.md` have our revision too, `12.1.0-4`.

An app's ports are others' programs and libraries it installs or is linked
with, each a recipe in its `package/ports/<port>/`: `build.sh`; `source`, its
release's address and SHA-256; `needs`, the ports beside it that it is built
with. One an app installs, as Games does its emulators, is released alone, by
the same `release` with a `port`, tagged `<port>-<version>-<revision>`, so a
release of the app builds none of them. `registry/ports/` names those. A port
can be our own program too, from its repository's release, as Games' Lovat is.

A driver that is no app's, as `virtio_gpu_3d` is, built in its own repository
and for one system alone, is in `registry/ports/` too, by a pull request here,
its words in `registry/<name>/app.json`.

A native game of Games' has a page, what Games shows of it before it is
installed: `page/` in an app's repository, or in a port's folder, with `info`,
a `key<tab>value` line each, and the pictures it names. Its release puts the
page in `registry/pages/<game>/`, and each system's repository that has the
game serves it, in `games/`. It
is shown there alone: to the store it is a part of Games', as an emulator is,
and no app, so it has no `app.json` or icon.

A release refuses a version released already, or one with no entry, before
it builds anything; its notes are the entry, each item on one line, with how
to install the app (`scripts/notes.sh`).

| Workflow | Does | Runs |
|---|---|---|
| `build` | builds an app's package for each system | in each app's pull request |
| `release` | checks its version and changes, builds it, releases it, and publishes it | in an app, by hand |
| `try` | builds an app with this branch's workflows and toolchain | here, by hand |
| `ci` | checks the registry, and publishes it | here, on each change |
| `toolchain` | makes what the apps are built with, and keeps it | here, when `cross/`, `patches/` or `opam/` changes |

## The toolchain

An app is built on Linux, and neither system is started. What builds it is in
`cross/`, a script a step, which `cross/run.sh TARGET` runs in a container, on
GitHub or on a Mac:

| Step | Makes |
|---|---|
| `gcc` | the C and C++ cross-compiler, from the system's own source |
| `haiku-tools` | Haiku's `rc`, `xres`, `mimeset`, `package` and their like, for Linux |
| `sysroot` | the headers and libraries of the system, out of its release image |
| `pdfhummus` | a library Markdown links into itself |
| `gmp` | a library HTTPS needs, linked into each app that uses it |
| `ocaml` | OCaml's cross-compiler, with our patch |
| `libraries` | the OCaml libraries the apps share, guitype among them |

A target is a system and an architecture, `cross/targets/<target>`: its
compiler's name, its system's image and packages, each pinned by its
SHA-256. Another is another such file, and nothing more: `scripts/targets.sh`
lists them for the workflows, the releases and the store. Its name is its
repository's at pkg.getsente.io, `airos-arm64` for `airos/arm64`, and ends the
names of its packages in a release, as two systems may share an architecture.
`cross/sources` pins everything else that is fetched.

`cross/toolchain.sh` keeps each target's in this repository's release
`toolchain`, named for a hash of all it is made from. A change to any of it
makes another, and a build that finds none kept makes its own.

`cross/run.sh TARGET APP` then builds the app in `src/APP`, by its recipe,
its `package/build.sh`. A recipe says what is in the package, with
`packages/lib.sh`'s functions: `ocaml_program`, `cxx_program`, `cxx_addon`,
`deskbar_menu`, `create_package`. `cross/run.sh TARGET APP/PORT` builds a port
alone; in a recipe, `configure`, `make`, `cmake`, `cmake_library` and `strip`
are the cross-compilers', and `linux_cmake` builds a tool to run there and then.
