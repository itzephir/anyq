"""Generate or verify every shipped anyq logo from the maintained SVG."""

import argparse
import copy
import json
import subprocess
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "branding/anyq.svg"
TAURI = ROOT / "node_modules/@tauri-apps/cli/tauri.js"


def rasterize(source, output, size=None):
    command = ["node", str(TAURI), "icon", str(source), "--output", str(output)]
    if size is not None:
        command.extend(["--png", str(size)])
    subprocess.run(command, check=True, capture_output=True)


def canonical_icns(data):
    if data[:4] != b"icns" or int.from_bytes(data[4:8], "big") != len(data):
        raise ValueError("Invalid generated ICNS header")
    chunks = []
    offset = 8
    while offset < len(data):
        size = int.from_bytes(data[offset + 4 : offset + 8], "big")
        if size < 8 or offset + size > len(data):
            raise ValueError("Invalid generated ICNS entry")
        chunks.append(data[offset : offset + size])
        offset += size

    # Tauri emits these keyed resources in randomized map order. Keep every
    # encoded image intact while making the container reproducible.
    return data[:8] + b"".join(sorted(chunks, key=lambda chunk: chunk[:4]))


def svg_bytes(element):
    return ET.tostring(element) + b"\n"


def composer_color(value):
    channels = [int(value[index : index + 2], 16) / 255 for index in (1, 3, 5)]
    return {"solid": "srgb:" + ",".join(f"{part:.5f}" for part in [*channels, 1])}


def generate(directory):
    ET.register_namespace("", "http://www.w3.org/2000/svg")
    original = ET.fromstring(SOURCE.read_bytes())
    variants, palettes = {}, {}
    for theme in ("light", "dark"):
        variant = copy.deepcopy(original)
        palette = {}
        for element in variant.iter():
            light = element.attrib.pop("data-light-fill", None)
            if light is not None:
                if theme == "light":
                    element.set("fill", light)
                palette[element.get("id")] = element.get("fill")
        variants[theme] = variant
        palettes[theme] = palette

    assets = {}
    for theme, variant in variants.items():
        for directory_name in ("website/assets", "apps/desktop/ui/assets"):
            assets[f"{directory_name}/anyq-{theme}.svg"] = svg_bytes(variant)
    adaptive = copy.deepcopy(variants["dark"])
    style = ET.SubElement(adaptive, "{http://www.w3.org/2000/svg}style")
    style.text = (
        "@media(prefers-color-scheme:light){"
        + "".join(f"#{key}{{fill:{value}}}" for key, value in palettes["light"].items())
        + "}"
    )
    assets["website/favicon.svg"] = svg_bytes(adaptive)
    assets["apps/desktop/icon.svg"] = svg_bytes(variants["light"])
    light_source = directory / "light.svg"
    light_source.write_bytes(assets["apps/desktop/icon.svg"])
    native = directory / "native"
    rasterize(light_source, native)
    for path in native.iterdir():
        if path.is_file():
            content = path.read_bytes()
            if path.suffix == ".icns":
                content = canonical_icns(content)
            assets[f"apps/desktop/icons/{path.name}"] = content

    tray = directory / "tray"
    rasterize(light_source, tray, 24)
    assets["apps/desktop/icons/tray/24x24.png"] = (tray / "24x24.png").read_bytes()

    template = copy.deepcopy(variants["dark"])
    tile = template.find("{http://www.w3.org/2000/svg}rect[@id='tile']")
    mark = template.find("{http://www.w3.org/2000/svg}g[@id='mark']")
    if tile is None or mark is None:
        raise ValueError("The source must contain the tile and mark elements")
    template.remove(tile)
    mark.set("fill", "#000000")
    monochrome = directory / "template.svg"
    monochrome.write_bytes(svg_bytes(template))
    assets["apps/desktop/tray.svg"] = monochrome.read_bytes()
    rasterize(monochrome, directory / "template", 24)
    assets["apps/desktop/icons/tray/24x24-template.png"] = (
        directory / "template/24x24.png"
    ).read_bytes()

    # The system chooses native app-icon appearances independently of the
    # panel's saved theme. Icon Composer keeps that choice available in Finder.
    rasterize(monochrome, directory / "composer", 1024)
    assets["apps/desktop/icons/anyq.icon/Assets/mark.png"] = (
        directory / "composer/1024x1024.png"
    ).read_bytes()

    def specializations(key):
        return [
            {"value": composer_color(palettes["light"][key])},
            {"appearance": "dark", "value": composer_color(palettes["dark"][key])},
        ]

    composer = {
        "fill-specializations": specializations("tile"),
        "groups": [
            {
                "layers": [
                    {
                        "name": "Queue",
                        "image-name": "mark.png",
                        "fill-specializations": specializations("mark"),
                        "glass": False,
                    }
                ],
                "shadow": {"kind": "neutral", "opacity": 0},
                "specular": False,
                "translucency": {"enabled": False, "value": 0},
            }
        ],
        "supported-platforms": {"squares": ["macOS"]},
    }
    assets["apps/desktop/icons/anyq.icon/icon.json"] = (
        json.dumps(composer, indent=2) + "\n"
    ).encode()
    return assets


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail without writing")
    parser.add_argument("--output", type=Path, default=ROOT)
    arguments = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="anyq-brand-") as temporary:
        assets = generate(Path(temporary))
    failures = []
    for name, content in sorted(assets.items()):
        target = arguments.output / name
        if arguments.check:
            if not target.is_file():
                failures.append(f"Missing brand asset: {name}")
            elif target.read_bytes() != content:
                failures.append(f"Stale brand asset: {name}")
        else:
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(content)
    if failures:
        raise SystemExit("\n".join(failures))
    print(
        f"{'Verified' if arguments.check else 'Generated'} {len(assets)} brand assets"
    )


if __name__ == "__main__":
    main()
