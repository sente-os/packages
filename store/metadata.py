#!/usr/bin/env python3
"""Lays out what Bento and Games show of each package, from its folder in the
registry, registry/<name>/: <name>.toml, and the pictures it names.

    metadata.py REGISTRY STORE

A file that is not what it should be, a picture it names that is missing, or
one in its folder it does not name, stops it, saying which. Of each package
with a release, it writes into STORE, beside the repositories gather.sh lays
out:

- for Bento, its title, categories, icon and screenshots, in the bulk files
  HaikuDepot reads from its server (src/apps/haikudepot/server/schema in
  Haiku), so that Bento reads ours as it reads Haiku's. A screenshot's code
  is the package's name and the picture's, by its content, as Games' are. A static server
  ignores the size HaikuDepot asks a screenshot at, so each is served as it
  was made;
- for Games, of each package that plays a game, its folder, in each system's
  repository that has it: <repository>/games/<name>/, and their names in
  <repository>/games/index. Each picture there is named by its content as
  well, cover-<digest>.jpg, and its file names it so, so that Games, which
  keeps a picture by its name, fetches one that changed;
- the store's page, index.html, which lists Sente's apps, those released from
  a repository of their own name, each with the line its release begins with.

What a package says of itself, its summary and description among it, is in
the package, and is not repeated here."""

import argparse
import datetime
import gzip
import html
import hashlib
import io
import json
import os
import re
import struct
import subprocess
import sys
import tarfile
import time
import tomllib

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

# What a package's file may have: each key, its kind, and whether it must.
PACKAGE = {
    "title": ("text", True),
    "categories": ("categories", True),
    "icon": ("icon", False),
    "screenshots": ("screenshots", False),
    "game": ("game", False),
}
GAME = {
    "title": ("text", True),
    "description": ("text", True),
    "developer": ("text", False),
    "publisher": ("text", False),
    "genre": ("text", False),
    "released": ("date", False),
    "store": ("url", False),
    "wikipedia": ("url", False),
    "cover": ("picture", False),
    "background": ("picture", False),
    "logo": ("picture", False),
    "screenshots": ("pictures", False),
}


class Problems:
    def __init__(self):
        self.all = []

    def add(self, where, what):
        self.all.append(f"{where}: {what}")


def check(table, shape, where, problems, pictures):
    """Each problem of TABLE against SHAPE, and the pictures it names."""
    for key in table:
        if key not in shape:
            problems.add(where, f"{key} is no key of it, which are {', '.join(shape)}")
    for key, (kind, required) in shape.items():
        if key not in table:
            if required:
                problems.add(where, f"it has no {key}")
            continue
        value, at = table[key], f"{where}: {key}"
        if kind == "text":
            if not isinstance(value, str) or not value.strip():
                problems.add(at, "is to be some text")
        elif kind == "categories":
            known = [code for code, _ in CATEGORIES]
            if not isinstance(value, list) or not all(v in known for v in value):
                problems.add(at, f"is to be a list of {', '.join(known)}")
            elif len(set(value)) != len(value):
                problems.add(at, "names one twice")
        elif kind == "date":
            if not isinstance(value, datetime.date) or isinstance(value, datetime.datetime):
                problems.add(at, "is to be a date, 1999-03-03")
        elif kind == "url":
            if not isinstance(value, str) or not re.fullmatch(r"https://\S+", value):
                problems.add(at, "is to be an https:// address")
        elif kind in ("icon", "picture"):
            if not isinstance(value, str):
                problems.add(at, "is to be a file's name")
            else:
                pictures.append((at, value, kind))
        elif kind in ("screenshots", "pictures"):
            if not isinstance(value, list) or not all(isinstance(v, str) for v in value):
                problems.add(at, "is to be a list of files' names")
            elif len(set(value)) != len(value):
                problems.add(at, "names one twice")
            else:
                pictures += [(at, v, kind) for v in value]
        elif kind == "game":
            if not isinstance(value, dict):
                problems.add(at, "is to be a table, [game]")
            else:
                check(value, GAME, f"{where}: [game]", problems, pictures)


def png_size(data):
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", data[16:24])


def read_package(registry, name, problems):
    """NAME's file, and the bytes of each picture it names; None if it is not
    what it should be."""
    folder = os.path.join(registry, name)
    path = os.path.join(folder, f"{name}.toml")
    try:
        with open(path, "rb") as file:
            package = tomllib.load(file)
    except FileNotFoundError:
        problems.add(folder, f"it has no {name}.toml")
        return None
    except tomllib.TOMLDecodeError as error:
        problems.add(path, str(error))
        return None
    before = len(problems.all)
    named = []
    check(package, PACKAGE, path, problems, named)
    files, kinds = {}, {}
    for at, picture, kind in named:
        file = os.path.join(folder, picture)
        if "/" in picture or not os.path.isfile(file):
            problems.add(at, f"{picture} is not in {folder}")
            continue
        with open(file, "rb") as data:
            files[picture] = data.read()
        kinds.setdefault(picture, set()).add(kind)
    for picture, kind in kinds.items():
        data = files[picture]
        if "icon" in kind and not data.startswith(b"ncif"):
            problems.add(path, f"its icon, {picture}, is no HVIF")
        if "screenshots" in kind and not png_size(data):
            problems.add(path, f"its screenshot {picture} is no PNG, which Bento shows")
    for extra in sorted(set(os.listdir(folder)) - set(files) - {f"{name}.toml", "release"}):
        problems.add(folder, f"{extra} is named by no key of {name}.toml")
    if len(problems.all) > before:
        return None
    return package, files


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


def add(tar, path, data, when):
    entry = tarfile.TarInfo(path)
    entry.size, entry.mtime = len(data), when
    tar.addfile(entry, io.BytesIO(data))


def fingerprinted(picture, data):
    """PICTURE's name, with a digest of its content before its extension:
    what Bento and Games keep a picture by, so that one that changes is
    another, fetched again."""
    stem, extension = os.path.splitext(picture)
    return f"{stem}-{hashlib.sha256(data).hexdigest()[:12]}{extension}"


def toml_value(value):
    """VALUE in TOML: a text, a date, or a list of texts."""
    if isinstance(value, list):
        return "[" + ", ".join(toml_value(v) for v in value) + "]"
    if isinstance(value, datetime.date):
        return value.isoformat()
    # A JSON string is a TOML basic string: the same quotes and escapes.
    return json.dumps(value, ensure_ascii=False)


def games_file(package, names):
    """What Games reads of PACKAGE: its title and its game, each picture
    renamed as NAMES has it."""
    lines = [f"title = {toml_value(package['title'])}", "", "[game]"]
    for key, value in package["game"].items():
        if key in ("cover", "background", "logo"):
            value = names[value]
        elif key == "screenshots":
            value = [names[v] for v in value]
        lines.append(f"{key} = {toml_value(value)}")
    return "\n".join(lines) + "\n"


def targets():
    """Each repository, with the architecture of its packages and the name of
    its system."""
    lines = subprocess.run(["bash", TARGETS_SCRIPT], check=True, capture_output=True, text=True).stdout
    return {repository: (arch, system)
            for _, repository, arch, system in (line.split("\t") for line in lines.splitlines())}


def page(store, apps, systems):
    """The store's page, of each app its name, title and what it is."""
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "index.html")) as file:
        text = file.read()
    listed = "\n".join(f'<li><a href="https://github.com/sente-os/{name}">{html.escape(title)}</a>: '
                       f"{html.escape(about)}</li>" for name, title, about in apps)
    add = "\n".join(f"<p>On {html.escape(system)}:</p>\n<pre>pkgman add-repo https://pkg.getsente.io/{repository}</pre>"
                    for repository, system in systems)
    install = "\n".join(f"pkgman install {name}" for name, _, _ in apps)
    text = text.replace("@APPS@", listed).replace("@ADD@", add).replace("@INSTALL@", install)
    with open(os.path.join(store, "index.html"), "w") as out:
        out.write(text)


def version(package, name, target):
    match = re.fullmatch(rf"{re.escape(name)}-([^-]+)-(\d+)-{re.escape(target)}\.hpkg", package)
    if not match:
        sys.exit(f"metadata: {package}: not a package of {name} for {target}")
    parts = (match.group(1).split(".") + ["", ""])[:3]
    return parts, int(match.group(2))


def lay_out(registry, store):
    problems = Problems()
    packages = {}
    for name in sorted(os.listdir(registry)):
        if os.path.isdir(os.path.join(registry, name)):
            packages[name] = read_package(registry, name, problems)
    if problems.all:
        sys.exit("metadata: " + "\nmetadata: ".join(problems.all))

    now = int(time.time() * 1000)
    systems = targets()
    architectures = {repository: arch for repository, (arch, _) in systems.items()}
    apps = []
    items = {repository: [] for repository in architectures}
    icons = []
    shots_out = os.path.join(store, "__pkgscreenshot")
    os.makedirs(shots_out, exist_ok=True)
    for name, (package, files) in packages.items():
        release = os.path.join(registry, name, "release")
        if not os.path.exists(release):
            print(f"metadata: {name}: not released yet")
            continue
        with open(release) as file:
            text = file.read().splitlines()
        lines = [words for words in map(str.split, text) if words and words[0] in architectures]
        if text and text[0].startswith("# ") and all(
                url.startswith(f"https://github.com/sente-os/{name}/") for _, url, _ in lines):
            apps.append((name, package["title"], text[0][2:]))
        if "icon" in package:
            icons.append((f"hicn/{name}/icon.hvif", files[package["icon"]]))
        screenshots = []
        for n, shot in enumerate(package.get("screenshots", []), 1):
            data = files[shot]
            width, height = png_size(data)
            # Bento keeps every package's in one folder, by its code: the
            # picture's name, by its content, after the package's.
            code = os.path.splitext(f"{name}-{fingerprinted(shot, data)}")[0]
            with open(os.path.join(shots_out, f"{code}.png"), "wb") as out:
                out.write(data)
            screenshots.append({"code": code, "length": len(data),
                                "width": width, "height": height,
                                "ordering": n})
        game = package.get("game")
        for repository, url, _ in lines:
            arch, target = architectures[repository], repository.replace("/", "-")
            file_name = url.rsplit("/", 1)[1]
            (major, minor, micro), revision = version(file_name, name, target)
            file_name = f"{file_name.removesuffix(f'-{target}.hpkg')}-{arch}.hpkg"
            path = os.path.join(store, repository, "packages", file_name)
            items[repository].append({
                "name": name,
                "createTimestamp": now,
                "modifyTimestamp": now,
                "pkgScreenshots": screenshots,
                "pkgCategories": [{"code": code} for code in package["categories"]],
                "pkgVersions": [{
                    "createTimestamp": now,
                    "modifyTimestamp": now,
                    "major": major,
                    "minor": minor,
                    "micro": micro,
                    "revision": revision,
                    "architectureCode": arch,
                    "title": package["title"],
                    "payloadLength": os.path.getsize(path),
                }],
            })
            if game:
                games = os.path.join(store, repository, "games")
                os.makedirs(os.path.join(games, name), exist_ok=True)
                shown = [game[k] for k in ("cover", "background", "logo") if k in game]
                names = {}
                for picture in shown + game.get("screenshots", []):
                    names[picture] = fingerprinted(picture, files[picture])
                    with open(os.path.join(games, name, names[picture]), "wb") as out:
                        out.write(files[picture])
                with open(os.path.join(games, name, f"{name}.toml"), "w") as out:
                    out.write(games_file(package, names))
                with open(os.path.join(games, "index"), "a") as index:
                    index.write(f"{name}\n")
        print(f"metadata: {name}: {' '.join(package['categories']) or 'no category'}, "
              f"{len(screenshots)} screenshots{', a game' if game else ''}")

    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "repo.info")) as file:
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
    page(store, apps, [(repository, system) for repository, (_, system) in systems.items()])
    archive = io.BytesIO()
    with tarfile.open(fileobj=archive, mode="w:gz") as tar:
        for path, data in [("hicn/info.json", json.dumps(info(now)).encode())] + icons:
            add(tar, path, data, now // 1000)
    os.makedirs(os.path.join(store, "__pkgicon"), exist_ok=True)
    with open(os.path.join(store, "__pkgicon", "all.tar.gz"), "wb") as out:
        out.write(archive.getvalue())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0],
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("registry", help="the registry, registry/")
    parser.add_argument("store", help="the store laid out, out/store/")
    arguments = parser.parse_args()
    lay_out(arguments.registry, arguments.store)
