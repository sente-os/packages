#!/usr/bin/env python3
"""What the store shows of each app: registry/APP/ has its words, app.json, its
icon, icon.hvif, and its screenshots, screenshot-1.png, screenshot-2.png, ...

    depot.py words APP [PAGE] < RECIPE

writes APP's app.json, from its recipe, package/build.sh: its SUMMARY,
DESCRIPTION and CATEGORIES; and, of a native game, its title from PAGE, the
info Games shows of it, its category games if its recipe names none.

    depot.py lay-out REGISTRY STORE REPO_INFO

writes the store's depot data in STORE, in the bulk files HaikuDepot reads from
its server (src/apps/haikudepot/server/schema in Haiku), of each app REGISTRY
has a release of. A static server ignores the size HaikuDepot asks a screenshot
at, so each is served as it was made."""

import datetime
import gzip
import hashlib
import io
import json
import os
import re
import shlex
import struct
import subprocess
import sys
import tarfile
import time

TARGETS_SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "scripts", "targets.sh")

# HaikuDepot's categories, in its codes, so that a package is filed the same
# in Bento and in HaikuDepot.
CATEGORIES = [
    ("audio", "Audio"),
    ("business", "Business"),
    ("development", "Development"),
    ("education", "Education"),
    ("fonts", "Fonts"),
    ("games", "Games"),
    ("graphics", "Graphics"),
    ("internetandnetwork", "Internet and Network"),
    ("productivity", "Productivity"),
    ("scienceandmathematics", "Science and Mathematics"),
    ("systemandutilities", "System and Utilities"),
    ("video", "Video"),
]


def fail(message):
    print(f"depot: {message}", file=sys.stderr)
    sys.exit(1)


def info(now):
    iso = datetime.datetime.fromtimestamp(now / 1000, datetime.UTC)
    iso = iso.strftime("%Y-%m-%d %H:%M:%S")
    return {
        "createTimestamp": now,
        "createTimestampIso": iso,
        "dataModifiedTimestamp": now,
        "dataModifiedTimestampIso": iso,
        "agentVersion": "1",
        "agent": "sente",
    }


def write_json(path, value):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    data = json.dumps(value, ensure_ascii=False).encode()
    with open(path, "wb") as out:
        out.write(gzip.compress(data, mtime=0))


def recipe(text):
    """The variables a recipe sets before it reads lib.sh."""
    fields = {}
    head = text.replace("\\\n", "").splitlines()
    for line in head:
        if line.startswith(". "):
            break
        if line.startswith("#") or not line.strip():
            continue
        for word in shlex.split(line, comments=True):
            key, sep, value = word.partition("=")
            if sep and re.fullmatch(r"[A-Z_]+", key):
                fields[key] = value
    return fields


def size(path, data):
    """The width and height of a PNG."""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        fail(f"{path} is no PNG")
    return struct.unpack(">II", data[16:24])


def words(name, page=None):
    fields = recipe(sys.stdin.read())
    if fields.get("NAME") != name:
        fail(f"{name}: its recipe names {fields.get('NAME')}")
    categories = fields.get("CATEGORIES", "games" if page else "").split()
    known = [code for code, _ in CATEGORIES]
    if not categories or not set(categories) <= set(known):
        fail(f"{name}: its recipe's CATEGORIES are '{' '.join(categories)}', not of {' '.join(known)}")
    title = {}
    if page:
        with open(page) as file:
            about = dict(line.rstrip("\n").split("\t", 1) for line in file if "\t" in line)
        if not about.get("title"):
            fail(f"{name}: {page} has no title")
        title = {"title": about["title"]}
    print(json.dumps({
        **title,
        "summary": fields["SUMMARY"],
        "description": fields["DESCRIPTION"],
        "categories": categories,
    }, ensure_ascii=False, indent=2))


def listing(folder):
    """An app's words, its icon or None, and its screenshots, in order."""
    present = set(os.listdir(folder)) - {"release"}
    files = {}
    for name in present:
        with open(os.path.join(folder, name), "rb") as file:
            files[name] = file.read()
    if "app.json" not in files:
        fail(f"{folder} has no app.json")
    app, icon = json.loads(files.pop("app.json")), files.pop("icon.hvif", None)
    shots = [f"screenshot-{n}.png" for n in range(1, len(files) + 1)]
    if set(shots) != set(files):
        fail(f"{folder}: {', '.join(sorted(files))}: its screenshots are to be "
             "screenshot-1.png, screenshot-2.png, ..., none left out, and nothing else")
    return app, icon, [(files[s], *size(os.path.join(folder, s), files[s])) for s in shots]


def add(tar, path, data, when):
    entry = tarfile.TarInfo(path)
    entry.size, entry.mtime = len(data), when
    tar.addfile(entry, io.BytesIO(data))


def targets():
    """Each repository, with the architecture of its packages."""
    lines = subprocess.run(["bash", TARGETS_SCRIPT], check=True, capture_output=True, text=True).stdout
    return {repository: arch for _, repository, arch, _ in (line.split("\t") for line in lines.splitlines())}


def version(package, name, target):
    match = re.fullmatch(rf"{re.escape(name)}-([^-]+)-(\d+)-{re.escape(target)}\.hpkg", package)
    if not match:
        fail(f"{package}: not a package of {name} for {target}")
    parts = (match.group(1).split(".") + ["", ""])[:3]
    return parts, int(match.group(2))


def lay_out(registry, store, repo_info):
    now = int(time.time() * 1000)
    architectures = targets()
    items = {repository: [] for repository in architectures}
    icons = []
    shots_out = os.path.join(store, "__pkgscreenshot")
    os.makedirs(shots_out, exist_ok=True)
    for name in sorted(os.listdir(registry)):
        folder = os.path.join(registry, name)
        if name in ("ports", "pages"):
            continue  # a port is shown by a folder of its own, as an app is, if it is a game
        app, icon, shots = listing(folder)
        release = os.path.join(folder, "release")
        if not os.path.exists(release):
            release = os.path.join(registry, "ports", name)
        if not os.path.exists(release):
            print(f"depot: {name}: not released yet")
            continue
        with open(release) as file:
            lines = [words for words in map(str.split, file) if words and words[0] in architectures]
        if icon:
            icons.append((f"hicn/{name}/icon.hvif", icon))
        screenshots = []
        for n, (data, width, height) in enumerate(shots, 1):
            # A reader keeps each by its code, so another picture is another code.
            code = f"{name}-{n}-{hashlib.sha256(data).hexdigest()[:12]}"
            with open(os.path.join(shots_out, f"{code}.png"), "wb") as out:
                out.write(data)
            screenshots.append({"code": code, "length": len(data),
                                "width": width, "height": height,
                                "ordering": n})
        for repository, url, _ in lines:
            arch, target = architectures[repository], repository.replace("/", "-")
            package = url.rsplit("/", 1)[1]
            (major, minor, micro), revision = version(package, name, target)
            package = f"{package.removesuffix(f'-{target}.hpkg')}-{arch}.hpkg"
            path = os.path.join(store, repository, "packages", package)
            items[repository].append({
                "name": name,
                "createTimestamp": now,
                "modifyTimestamp": now,
                "isDesktop": True,
                "isNativeDesktop": True,
                "prominenceOrdering": 1000,
                "derivedRatingSampleSize": 0,
                "hasChangelog": False,
                "pkgScreenshots": screenshots,
                "pkgCategories": [{"code": code} for code in app["categories"]],
                "pkgVersions": [{
                    "createTimestamp": now,
                    "modifyTimestamp": now,
                    "major": major,
                    "minor": minor,
                    "micro": micro,
                    "revision": revision,
                    "architectureCode": arch,
                    "title": app.get("title", name.capitalize()),
                    "summary": app["summary"],
                    "description": app["description"],
                    "payloadLength": os.path.getsize(path),
                }],
            })
        print(f"depot: {name}: {' '.join(app['categories'])}, "
              f"{'an icon' if icon else 'no icon'}, {len(screenshots)} screenshots")

    with open(repo_info) as file:
        template = file.read()
    sources = []
    for repository, arch in architectures.items():
        code = "sente_" + repository.replace("/", "_")
        identifier = re.search(r"^identifier (.+)$", template, re.M).group(1)
        identifier = identifier.replace("@TARGET@", repository)
        sources.append({
            "code": code,
            "identifier": identifier,
            "repoInfoUrl": f"https://pkg.getsente.io/{repository}/repo.info",
            "architectureCode": arch,
            "extraIdentifiers": [],
            "repositorySourceMirrors": [{
                "baseUrl": f"https://pkg.getsente.io/{repository}",
                "isPrimary": True,
            }],
        })
        write_json(os.path.join(store, "__pkg", f"all-{code}-en.json.gz"),
                   {"info": info(now), "items": items[repository]})
    write_json(os.path.join(store, "__repository", "all-en.json.gz"), {
        "info": info(now),
        "items": [{
            "code": "sente",
            "name": "Sente",
            "description": "Sente's apps and games",
            "informationUrl": "https://getsente.io",
            "repositorySources": sources,
        }],
    })
    write_json(os.path.join(store, "__reference", "all-en.json.gz"), {
        "info": info(now),
        "countries": [],
        "naturalLanguages": [{
            "code": "en", "languageCode": "en", "name": "English",
            "isPopular": True, "hasData": True, "hasLocalizationMessages": True,
        }],
        "pkgCategories": [{"code": code, "name": label} for code, label in CATEGORIES],
        "userRatingStabilities": [],
    })
    archive = io.BytesIO()
    with tarfile.open(fileobj=archive, mode="w:gz") as tar:
        for path, data in [("hicn/info.json", json.dumps(info(now)).encode())] + icons:
            add(tar, path, data, now // 1000)
    os.makedirs(os.path.join(store, "__pkgicon"), exist_ok=True)
    with open(os.path.join(store, "__pkgicon", "all.tar.gz"), "wb") as out:
        out.write(archive.getvalue())


if __name__ == "__main__":
    commands = {("words", 1): words, ("words", 2): words, ("lay-out", 3): lay_out}
    command = commands.get((sys.argv[1] if len(sys.argv) > 1 else "", len(sys.argv) - 2))
    if not command:
        fail(__doc__)
    command(*sys.argv[2:])
