#!/usr/bin/env python3
"""Put the 3D models' pictures into the app (SitePicture, iPhone/AR/HolySitePage.swift).

    python3 Scripts/site_pictures.py <folder>

<folder> holds kaaba.png, nabawi.png, aqsa.png and hajj.png as `SitePicture.make` draws them, 1200 by 750.
`IslamPicturesTests.testTheModelsPicturesAreTheModels` draws all four, and when one no longer looks like its
model it says which folder it left the new ones in. Each becomes two images in Resources/Images.xcassets/Models:
the whole picture for a page, and a small square for a row.
"""
import json, os, subprocess, sys, tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "Resources", "Images.xcassets", "Models")
SITES = ["kaaba", "nabawi", "aqsa", "hajj"]
INFO = {"author": "xcode", "version": 1}


def write(path, value):
    with open(path, "w", encoding="utf-8") as file:
        json.dump(value, file, indent=2, separators=(",", " : "))
        file.write("\n")


def image_set(name, source, steps):
    folder = os.path.join(OUT, f"{name}.imageset")
    os.makedirs(folder, exist_ok=True)
    file = f"{name}.heic"
    with tempfile.TemporaryDirectory() as scratch:
        # One step at a time: sips given two at once does them in an order of its own.
        for number, step in enumerate(steps):
            made = os.path.join(scratch, f"{number}.png")
            subprocess.run(["sips", *step, source, "--out", made], check=True, stdout=subprocess.DEVNULL)
            source = made
        subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", "70", source,
                        "--out", os.path.join(folder, file)], check=True, stdout=subprocess.DEVNULL)
    write(os.path.join(folder, "Contents.json"), {"images": [{"filename": file, "idiom": "universal"}], "info": INFO})
    print(f"{name}: {os.path.getsize(os.path.join(folder, file)) // 1024} KB")


def main():
    pictures = {site: os.path.join(sys.argv[1], f"{site}.png") for site in SITES}
    missing = [path for path in pictures.values() if not os.path.exists(path)]
    if missing:
        sys.exit("missing: " + ", ".join(missing))
    os.makedirs(OUT, exist_ok=True)
    write(os.path.join(OUT, "Contents.json"), {"info": INFO})
    for site, path in pictures.items():
        name = f"{site.capitalize()} Model"
        image_set(name, path, [])
        # The middle of the picture, 44 points at three pixels each.
        image_set(f"{name} Tile", path, [["-c", "750", "750"], ["-Z", "132"]])


main()
