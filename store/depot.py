#!/usr/bin/env python3
"""What the store shows of each app: registry/APP/ has its words, app.json, its
icon, icon.hvif, and its screenshots, screenshot-1.png, screenshot-2.png, ...

    depot.py words APP < RECIPE

writes APP's app.json, from its recipe, package/build.sh: its SUMMARY,
DESCRIPTION and CATEGORIES.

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
import sys
import tarfile
import time

TARGETS = {"haiku/x86_64": "x86_64", "airos/arm64": "arm64"}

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


def words(name):
    fields = recipe(sys.stdin.read())
    if fields.get("NAME") != name:
        fail(f"{name}: its recipe names {fields.get('NAME')}")
    categories = fields.get("CATEGORIES", "").split()
    known = [code for code, _ in CATEGORIES]
    if not categories or not set(categories) <= set(known):
        fail(f"{name}: its recipe's CATEGORIES are '{' '.join(categories)}', not of {' '.join(known)}")
    print(json.dumps({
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


def version(package, name, arch):
    match = re.fullmatch(rf"{re.escape(name)}-([^-]+)-(\d+)-{arch}\.hpkg", package)
    if not match:
        fail(f"{package}: not a package of {name} for {arch}")
    parts = (match.group(1).split(".") + ["", ""])[:3]
    return parts, int(match.group(2))


def lay_out(registry, store, repo_info):
    now = int(time.time() * 1000)
    items = {target: [] for target in TARGETS}
    icons = []
    shots_out = os.path.join(store, "__pkgscreenshot")
    os.makedirs(shots_out, exist_ok=True)
    for name in sorted(os.listdir(registry)):
        folder = os.path.join(registry, name)
        if name == "ports":
            continue  # an app installs them, and no store shows them
        app, icon, shots = listing(folder)
        if not os.path.exists(os.path.join(folder, "release")):
            print(f"depot: {name}: not released yet")
            continue
        with open(os.path.join(folder, "release")) as file:
            lines = [words for words in map(str.split, file) if words and words[0] in TARGETS]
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
        for target, url, _ in lines:
            arch = TARGETS[target]
            package = url.rsplit("/", 1)[1]
            (major, minor, micro), revision = version(package, name, arch)
            path = os.path.join(store, target, "packages", package)
            items[target].append({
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
                    "title": name.capitalize(),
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
    for target, arch in TARGETS.items():
        identifier = re.search(r"^identifier (.+)$", template, re.M).group(1)
        identifier = identifier.replace("@TARGET@", target)
        sources.append({
            "code": f"sente_{arch}",
            "identifier": identifier,
            "repoInfoUrl": f"https://pkg.getsente.io/{target}/repo.info",
            "architectureCode": arch,
            "extraIdentifiers": [],
            "repositorySourceMirrors": [{
                "baseUrl": f"https://pkg.getsente.io/{target}",
                "isPrimary": True,
            }],
        })
        write_json(os.path.join(store, "__pkg", f"all-sente_{arch}-en.json.gz"),
                   {"info": info(now), "items": items[target]})
    write_json(os.path.join(store, "__repository", "all-en.json.gz"), {
        "info": info(now),
        "items": [{
            "code": "sente",
            "name": "Sente",
            "description": "Sente's apps",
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
    commands = {("words", 1): words, ("lay-out", 3): lay_out}
    command = commands.get((sys.argv[1] if len(sys.argv) > 1 else "", len(sys.argv) - 2))
    if not command:
        fail(__doc__)
    command(*sys.argv[2:])
