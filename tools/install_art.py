#!/usr/bin/env python3
"""Installe les lots de art/pixellab/out/ et art/ui/out/ dans assets/ et fusionne les manifests. À relancer dès qu'une planche change :

  tools/build_art.py && tools/build_ui.py && tools/install_art.py && "$(tool/setup-godot.sh)" --headless --path . --import

Restent dessinés par tools/make_placeholders.py : cliff, wall, stakes, fx.png et icon.png."""
import json
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC, DST = ROOT / "art/pixellab/out", ROOT / "assets"
UI = ROOT / "art/ui/out"
KEPT_PROPS, KEPT_BACKS = ("wall", "stakes"), ("cliff",)


def put(name):
    """Copie seulement ce qui a changé, pour ne pas réimporter le reste."""
    src, dst = UI / name[3:] if name.startswith("ui/") else SRC / name, DST / name
    dst.parent.mkdir(parents=True, exist_ok=True)
    if not dst.exists() or dst.read_bytes() != src.read_bytes():
        shutil.copyfile(src, dst)
        print("  ", name)


def main():
    new = json.loads((SRC / "manifest.json").read_text())
    old = json.loads((DST / "manifest.json").read_text())
    for name in KEPT_PROPS:
        new["props"][name] = old["props"][name]
    for name in KEPT_BACKS:
        new["backgrounds"][name] = old["backgrounds"][name]
    # Fin de boucle = fin du fichier : le moteur ne règle que le point de reprise.
    new["music"] = {n: {"file": m["file"], "loop_offset": m["loop_start"]} for n, m in json.loads((SRC / "music/music.json").read_text()).items()}
    new["ui"] = json.loads((UI / "ui.json").read_text())
    files = [c["file"] for c in new["ui"].values()]
    files += [c["file"] for c in new["characters"].values()] + [new["icons"]["file"]]
    files += [p["file"] for n, p in new["props"].items() if n not in KEPT_PROPS]
    files += [f for n, f in new["backgrounds"].items() if n not in KEPT_BACKS]
    files += [m["file"] for m in new["music"].values()]
    for f in files:
        put(f)
    (DST / "manifest.json").write_text(json.dumps(new, indent=1, ensure_ascii=False) + "\n")
    print(len(files), "fichiers en place")


if __name__ == "__main__":
    main()
