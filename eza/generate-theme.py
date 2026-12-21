#!/usr/bin/env python3
"""Rebuild the per-file colors at the end of eza/theme.yml.

Everything above MARKER is the hand-written Monokai part and is kept as is.
Below it, each file name and extension gets the color of its icon in the
Material Icon Theme (the most used fill in the icon's SVG), and colors.json
from github-file-list-beautifier-plus fills in the types Material lacks.

Usage: python3 eza/generate-theme.py [output path, default eza/theme.yml]
"""

import collections
import json
import os
import re
import subprocess
import sys
import tempfile
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
THEME = os.path.join(HERE, "theme.yml")
MARKER = "# Per-file colors from the Material Icon Theme"
MATERIAL_REPO = "https://github.com/PKief/vscode-material-icon-theme.git"
COLORS_JSON = (
    "https://raw.githubusercontent.com/ChinaGodMan/UserScripts/main/"
    "github-file-list-beautifier-plus/colors.json"
)
COLOR_NAMES = {"red": "#ff0000"}


def read(path):
    with open(path) as f:
        return f.read()


def fetch_material(tmp):
    """Sparse-clone only the icons and the extension map; return the commit."""
    repo = os.path.join(tmp, "material")
    git = ["git", "-C", repo]
    subprocess.run(
        [
            "git",
            "clone",
            "-q",
            "--depth",
            "1",
            "--filter=blob:none",
            "--sparse",
            MATERIAL_REPO,
            repo,
        ],
        check=True,
    )
    subprocess.run(
        git
        + [
            "sparse-checkout",
            "set",
            "--no-cone",
            "/icons/",
            "/src/core/icons/fileIcons.ts",
        ],
        check=True,
    )
    commit = subprocess.run(
        git + ["log", "-1", "--format=%h %cs"],
        check=True,
        capture_output=True,
        text=True,
    )
    return repo, commit.stdout.strip()


def parse_file_icons(path):
    """Map extensions and file names to icon names from fileIcons.ts."""
    chunks = re.split(r"\{\s*name: '", read(path))[1:]
    extensions, filenames = {}, {}
    for chunk in chunks:
        icon = chunk.split("'", 1)[0]
        # extensions are lowercased, file names keep their case (XamlStyler.json)
        for key, target, fold in (
            ("fileExtensions", extensions, str.lower),
            ("fileNames", filenames, str),
        ):
            found = re.search(key + r":\s*\[(.*?)\]", chunk, re.DOTALL)
            if found:
                for name in re.findall(r"'([^']+)'", found.group(1)):
                    target.setdefault(fold(name), icon)
    return extensions, filenames


def icon_color(icons_dir, icon):
    """The most used fill color in an icon's SVG, or None."""
    path = os.path.join(icons_dir, icon + ".svg")
    if not os.path.exists(path):
        return None
    fills = re.findall(r"fill[=:]\s*\"?(#[0-9a-fA-F]{6}|#[0-9a-fA-F]{3})\b", read(path))
    fills = [
        f.lower() if len(f) == 7 else "#" + "".join(ch * 2 for ch in f[1:].lower())
        for f in fills
    ]
    return collections.Counter(fills).most_common(1)[0][0] if fills else None


def name_forms(name):
    """Material matches names in any case, eza exactly: add Dockerfile and README.md forms."""
    if name.startswith("."):
        return [name]
    stem, dot, rest = name.partition(".")
    return [name, name[:1].upper() + name[1:], stem.upper() + dot + rest]


def quote(text):
    return '"' + text.replace("\\", "\\\\").replace('"', '\\"') + '"'


def entry(name, color):
    color = quote(color.upper())
    return f"  {quote(name)}: {{ filename: {{ foreground: {color} }}, icon: {{ style: {{ foreground: {color} }} }} }}\n"


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else THEME
    theme = read(THEME)
    if MARKER in theme:
        theme = theme[: theme.index(MARKER)]
    base = theme.rstrip("\n") + "\n\n"

    with tempfile.TemporaryDirectory() as tmp:
        repo, commit = fetch_material(tmp)
        ext_icons, name_icons = parse_file_icons(
            os.path.join(repo, "src/core/icons/fileIcons.ts")
        )
        icons_dir = os.path.join(repo, "icons")
        extensions = {}
        for ext, icon in ext_icons.items():
            color = icon_color(icons_dir, icon)
            # eza matches only the last extension, so compound ones never apply
            if color and "." not in ext:
                extensions[ext] = color
        filenames = {}
        for name, icon in name_icons.items():
            color = icon_color(icons_dir, icon)
            if color:
                filenames[name] = color

    with urllib.request.urlopen(COLORS_JSON, timeout=30) as response:
        extra = json.load(response)
    for key, value in extra.items():
        color = COLOR_NAMES.get(value["color"], value["color"])
        (filenames if "." in key else extensions).setdefault(key, color)

    all_names = {}
    for name, color in filenames.items():
        for form in name_forms(name):
            all_names.setdefault(form, color)

    with open(out, "w") as f:
        f.write(base)
        f.write(MARKER + " (PKief/vscode-material-icon-theme)\n")
        f.write("# and github-file-list-beautifier-plus colors.json, generated.\n")
        f.write("# prettier-ignore\nfilenames:\n")
        f.writelines(entry(name, all_names[name]) for name in sorted(all_names))
        f.write("\n# prettier-ignore\nextensions:\n")
        f.writelines(entry(ext, extensions[ext]) for ext in sorted(extensions))
    print(
        f"Material {commit}: {len(all_names)} file names, {len(extensions)} extensions -> {out}"
    )


if __name__ == "__main__":
    main()
