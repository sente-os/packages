# packages

The packages of Sente's apps, for [Haiku](https://www.haiku-os.org), at [pkg.getsente.io](https://pkg.getsente.io),
and the toolchain the apps are built with.

A package is built in its own repository, which releases it, by the
workflows here. `registry/` is what the store has, a folder a package,
`registry/<name>/`:

| File | Is | Changed by |
|---|---|---|
| `release` | the release pkgman installs, its packages' addresses and SHA-256 | each release |
| `<name>.toml` | what the store shows of it beyond what the package says of itself | a pull request here |
| the pictures `<name>.toml` names | its icon, its screenshots, a game's cover, background and logo | a pull request here |

A release publishes itself, by a pull request the App sente-registry opens
here (`scripts/publish.sh`), which writes its `release` alone and merges once
its checks pass. An app's `release.yml` passes on the App's key,
`REGISTRY_APP_PRIVATE_KEY`, and no other secret. A release refuses a package
with no `<name>.toml` here, which the store needs to show it.

What a package says of itself is in the package, from its recipe: its name,
version, summary, description, licence, copyright and homepage, so pkgman and
HaikuDepot show it whole, with no store. Its summary is one line of at most 70
characters, with no full stop, that does not begin with its name, as
HaikuPorts has it. `<name>.toml` has only what the store adds, in
[TOML](https://toml.io):

```toml
title = "Cally"                       # the name Bento shows
categories = ["productivity"]         # HaikuDepot's codes; none for a library
icon = "icon.hvif"                    # if it has one
screenshots = ["screenshot-1.png"]    # PNG, its window on the desktop, 16:10, in order
```

A package that plays a game has the game's page too, what Games shows of it,
which is the game's and not the package's:

```toml
[game]
title = "Heroes of Might and Magic III"
developer = "New World Computing"     # developer, publisher, genre, released,
publisher = "3DO"                     # store and wikipedia, if it has them
genre = "Strategy"
released = 1999-03-03
store = "https://www.gog.com/game/heroes_of_might_and_magic_3_complete_edition"
wikipedia = "https://en.wikipedia.org/wiki/Heroes_of_Might_and_Magic_III"
cover = "cover.jpg"
background = "background.jpg"
logo = "logo.png"
screenshots = ["screenshot-1.jpg"]
description = """
What the game is, and what of the original it needs.
"""
```

So a new screenshot, a game's link to a store or a better word is a pull
request here, and builds nothing. Each change here publishes pkg.getsente.io
again: `store/gather.sh` lays out the packages, and `store/metadata.py` checks
each `<name>.toml`, refusing one that is not what it should be or a picture
it names or leaves out, and lays out what Bento and Games read, in the files
HaikuDepot reads from Haiku's depot server, so that Bento reads ours as it
reads Haiku's. A package with no `release` yet is not in the store.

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
release of the app builds none of them, and is in the registry as any package
is. A port can be our own program too, from its repository's release, as
Games' Lovat is. A driver that is no app's, as `virtio_gpu_3d` is, built in
its own repository and for one system alone, is in the registry by a pull
request here.

A release refuses a version released already, or one with no entry, before
it builds anything; its notes are the entry, each item on one line, with how
to install the app (`scripts/notes.sh`).

| Workflow | Does | Runs |
|---|---|---|
| `check` | checks a change to an app: its lint and tests, and its package, built by `build` | in each app's pull request, and on its `main`; here, on Cally, in a pull request that changes what apps are checked or built with |
| `build` | builds an app's package for each system | in `check`, `release` and `try` |
| `release` | checks its version and changes, builds it, tries it in a new system, releases it, and publishes it | in an app, by hand |
| `try` | builds an app with this branch's workflows and toolchain, and tries it in a new system | here, by hand |
| `ci` | checks the registry, publishes it, and has getsente.io built again | here, on each change |
| `toolchain` | makes what the apps are built with, and keeps it | here, when `cross/`, `patches/` or `opam/` changes |
| `sources` | keeps Sente's copy of each archive a build is made from | here, when `cross/sources` or a target changes; by hand, with an app, for its ports |

## The toolchain

An app is built on Linux, with neither system started. What builds it is in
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
SHA-256, and the oldest system its packages are for, `SINCE`, which getsente.io
shows. Another is another such file, and nothing more: `scripts/targets.sh`
lists them for the workflows, the releases and the store. Its name is its
repository's at pkg.getsente.io, `airos-arm64` for `airos/arm64`, and ends the
names of its packages in a release, as two systems may share an architecture.
`cross/sources` pins everything else that is fetched.

Each archive pinned so, and each an app's `package/source` or a port's
`source` pins, has Sente's copy in this repository's release `sources`, named
by its SHA-256, which a build fetches first and the archive's own server only
when it has none: a server of another's that turns GitHub away, or drops a
file, fails no build. `scripts/sources.sh` keeps them, on each change to
`cross/` and in each release of another's app or a port.

`cross/toolchain.sh` keeps each target's in this repository's release
`toolchain`, named for a hash of all it is made from. A change to any of it
makes another, and a build that finds none kept makes its own.

`cross/run.sh TARGET APP` then builds the app in `src/APP`, by its recipe,
its `package/build.sh`. A recipe says what is in the package, with
`packages/lib.sh`'s functions: `ocaml_program`, `cxx_program`, `cxx_addon`,
`deskbar_menu`, `create_package`. `cross/run.sh TARGET APP/PORT` builds a port
alone; in a recipe, `configure`, `make`, `cmake`, `cmake_library` and `strip`
are the cross-compilers', and `linux_cmake` builds a tool to run there and then.

## Trying a package

`vm/run.sh` starts a system's release image in QEMU, new each time, installs a
package in it with `pkgman`, and starts each of its programs that has a window,
twice. It fails if the package does not install, a program shows no window in
two minutes, or does not quit with 0 when `hey` asks it to.

What an app does beyond that is its own test, `test/installed/test_installed.ml`
in its repository, as Cally's: OCaml, with Alcotest, which drives the installed
app with `hey`. It is built for the system with the app and run after the above.
A line `press KEY...` it prints is pressed on the machine's keyboard, in QEMU's
names for keys: `press alt-spc`.

`release` and `try` run it on what they build, and a failure on either system
stops them: nothing is released for one alone. The run keeps the log and a
picture of each window, as `started-<target>`.

By hand, on Linux or a Mac with QEMU:

```sh
bash cross/run.sh airos-arm64 haiku-tools   # once
bash vm/run.sh airos-arm64 cally-0.2.5-1-airos-arm64.hpkg
```

With an app's own test, once `cross/run.sh airos-arm64 cally` has built both from
`src/cally`:

```sh
bash vm/run.sh airos-arm64 out/cross/airos-arm64/{packages/cally-*.hpkg,tests/cally}
```

The log and pictures are then in `out/vm/airos-arm64/`.
