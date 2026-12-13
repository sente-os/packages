# packages

The packages of Sente's apps, for [Haiku](https://www.haiku-os.org) and
[air/OS](https://airos.works), at [pkg.getsente.io](https://pkg.getsente.io),
and the disks the apps are built in.

An app's package is built in its own repository, which releases it, by the
workflows here. `registry/` names the releases pkgman installs: a release
publishes itself, by a pull request the App sente-registry opens here
(`scripts/publish.sh`), which merges once its checks pass. An app's
`release.yml` passes its secrets on (`secrets: inherit`), the App's key among
them.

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

A release refuses a version released already, or one with no entry, before
it builds anything; its notes are the entry, each item on one line, with how
to install the app (`scripts/notes.sh`).

| Workflow | Does | Runs |
|---|---|---|
| `build` | builds and tries an app's package, in Haiku, and for a release in air/OS | in each app's pull request |
| `release` | checks its version and changes, builds it for both systems, releases it with its ports, and publishes it | in an app, by hand |
| `try` | builds an app's main with this branch's workflows and disks | here, by hand |
| `ci` | checks the registry, and publishes it | here, on each change |
| `toolchain` | makes the disks the apps are built in, each kept once Cally builds in it | here, by hand |

## The disks

A system's disk is the system as its makers release it, Haiku R1/beta6 from
haiku-os.org and air/OS from its release, installed on a new disk of 12 GiB
as Haiku's Installer does, with what our apps are built with installed: the compiler and tools, OCaml, dune and opam
(`packages/`), the OCaml libraries that change seldom (`provision/opam`,
`opam/`), and
PDFHummus, which Markdown links into itself. `toolchain` keeps one a system
in this repository's release `toolchain`, with the packages of ours it
installed; an app's build starts a copy, runs `vm/app.sh` in it, and throws
it away. `vm/` holds all of it, the same for both systems: each starts from
UEFI and an NVMe disk in QEMU, with KVM for Haiku on x86_64, emulated, and
slower, for air/OS on arm64. An image is installed, not started itself: a
system started from its image keeps nothing it writes.

Make them again when one of those changes: OCaml, a library of
`provision/opam`, a system's release (`vm/disk.sh`). guitype is not one: an
app's build installs what its `.opam` file asks for, the newest guitype it
allows among them, so a release of guitype needs nothing here.
