"""Builds the game for CrazyGames: python3 tools/portal/build.py [output folder]

Writes <output folder>/site (to try in a browser) and <output folder>/nardy-racing-crazygames.zip (to upload).
Needs Godot 4.4.1 with its web export templates; set GODOT if the program is not called "godot".
"""
import gzip
import os
import re
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]  # the repository's top folder
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else REPO / "build" / "crazygames").resolve()  # where results go
GODOT = os.environ.get("GODOT", "godot")  # the Godot program
PROP_TEXTURE = 256  # longest side of scenery textures in this build (px); halves their download
LIMIT = 20_000_000  # CrazyGames offers a game on phones only when it downloads less than this (bytes)

project = OUT / "project"  # a copy of the game, so that the texture setting does not touch the real one
site = OUT / "site"  # the finished web page
for folder in (project, site):
    shutil.rmtree(folder, ignore_errors=True)
shutil.copytree(REPO / "godot", project, ignore=shutil.ignore_patterns(".godot", "export"))
site.mkdir(parents=True)

for settings in project.glob("models/prop-*.webp.import"):  # settings: how Godot imports one scenery texture
    text = settings.read_text()
    changed = re.sub(r"process/size_limit=\d+", f"process/size_limit={PROP_TEXTURE}", text)
    assert changed != text, f"no size limit to set in {settings.name}"
    settings.write_text(changed)

# Scenery that no script or track mentions never appears, so it is left out.
words = " ".join(f.read_text() for f in [*project.glob("scripts/*.gd"), *project.glob("tracks/*.tscn")])  # all the code
for model in project.glob("models/prop-*.glb"):
    name = model.stem.removeprefix("prop-")  # what the code calls this model
    if not re.search(rf"\b{name}\b", words):
        for file in project.glob(f"models/{model.stem}[._]*"):  # the model, its textures and their import settings
            file.unlink()

# The first import exits non-zero on warnings, so its result is judged by the export instead.
subprocess.run([GODOT, "--headless", "--path", project, "--import"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
subprocess.run([GODOT, "--headless", "--path", project, "--export-release", "Web", site / "index.html"],
               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

page = site / "index.html"
html = page.read_text()  # the page Godot wrote
assert html.count("</head>") == 1
page.write_text(html.replace("</head>", (REPO / "tools/portal/crazygames.html").read_text() + "</head>"))
loading = REPO / "tools/portal/loading.jpg"  # picture shown while the game downloads
if loading.exists():
    shutil.copy(loading, site / "index.png")  # browsers go by the contents, not the name

for name in ("index.wasm", "index.pck"):  # crazygames.html unpacks these in the browser
    plain = site / name
    (site / f"{name}.gz").write_bytes(gzip.compress(plain.read_bytes(), 9, mtime=0))
    plain.unlink()

archive = OUT / "nardy-racing-crazygames.zip"
with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as bundle:
    for file in sorted(site.iterdir()):
        bundle.write(file, file.name)
total = sum(file.stat().st_size for file in site.iterdir())  # everything a new player downloads (bytes)
print(f"{archive}\n{total / 1e6:.1f} MB to download")
if total > LIMIT:
    sys.exit(f"over the {LIMIT / 1e6:.0f} MB limit for phones")
