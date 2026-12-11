# packages

The packages of Sente's apps, for [Haiku](https://www.haiku-os.org) and
[air/OS](https://airos.works), at [pkg.getsente.io](https://pkg.getsente.io).

An app's package is built in its own repository, which releases it, by the
workflows here. `registry/` names the releases pkgman installs: an app's is
published by `scripts/publish.sh <app>`, whose pull request merges once its
checks pass.

| Workflow | Does | Runs |
|---|---|---|
| `build` | builds and tries an app's package | in each app's pull request |
| `release` | builds it for both systems, and releases it | in an app, by hand |
| `ci` | checks the registry, and publishes it | here, on each change |
| `toolchain` | keeps what the apps are built with | here, by hand |
