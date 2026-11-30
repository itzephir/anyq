"""Generate or verify every shipped anyq logo from the maintained SVG."""

import argparse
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


def generate(directory):
    source = SOURCE.read_bytes()
    assets = {
        "website/favicon.svg": source,
        "apps/desktop/icon.svg": source,
        "apps/desktop/ui/assets/anyq.svg": source,
    }
    native = directory / "native"
    rasterize(SOURCE, native)
    for path in native.iterdir():
        if path.is_file():
            content = path.read_bytes()
            if path.suffix == ".icns":
                content = canonical_icns(content)
            assets[f"apps/desktop/icons/{path.name}"] = content

    tray = directory / "tray"
    rasterize(SOURCE, tray, 24)
    assets["apps/desktop/icons/tray/24x24.png"] = (tray / "24x24.png").read_bytes()

    ET.register_namespace("", "http://www.w3.org/2000/svg")
    template = ET.fromstring(source)
    tile = template.find("{http://www.w3.org/2000/svg}rect[@id='tile']")
    mark = template.find("{http://www.w3.org/2000/svg}g[@id='mark']")
    if tile is None or mark is None:
        raise ValueError("The source must contain the tile and mark elements")
    template.remove(tile)
    mark.set("fill", "#000000")
    monochrome = directory / "template.svg"
    monochrome.write_bytes(ET.tostring(template) + b"\n")
    assets["apps/desktop/tray.svg"] = monochrome.read_bytes()
    rasterize(monochrome, directory / "template", 24)
    assets["apps/desktop/icons/tray/24x24-template.png"] = (
        directory / "template/24x24.png"
    ).read_bytes()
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
