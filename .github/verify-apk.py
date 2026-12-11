"""Match the exported textures and sounds to this checkout's Godot import."""
from pathlib import Path
import re
import sys
import zipfile

with zipfile.ZipFile(sys.argv[1]) as apk:
    for resource in ("main.tscn.remap", "cars/vaz_21099.tscn.remap",
                     "default_bus_layout.tres.remap", "audio/sound.gdc",
                     "cars/paint.gdshader", "cars/engines.gdc"):
        if not apk.read("assets/" + resource):
            sys.exit(f"Empty resource: {resource}")
    for suffix in ("wav", "png"):
        files = list(Path("assets").rglob("*." + suffix))
        if not files:
            sys.exit(f"No {suffix} files found")
        for source in files:
            metadata = Path(str(source) + ".import").read_text()
            paths = re.findall(r'^path(?:\.\w+)?="res://([^"]+)"', metadata, re.M)
            if not any("assets/" + p in apk.namelist() and
                       apk.read("assets/" + p) == Path(p).read_bytes() for p in paths):
                sys.exit(f"Missing or outdated resource: {source}")
        print(f"Verified {len(files)} imported {suffix} files")
