"""Compare headed-browser screen pixels using the native screenshot contract."""

import json
import sys
import time
from pathlib import Path

from desktop.screenshots import Screenshots, changed_pixels, platform_name
from PIL import Image, ImageGrab

ROOT = Path(__file__).resolve().parents[1]
CONFIGURATION = json.loads((ROOT / "tests/website/config.json").read_text())


def capture(stem):
    geometry = json.loads(Path(stem + ".json").read_text())
    width, height = geometry["width"], geometry["height"]
    border = (geometry["outerWidth"] - width) / 2
    x = geometry["x"] + border
    y = geometry["y"] + geometry["outerHeight"] - height - border
    box = (round(x), round(y), round(x + width), round(y + height))
    with Image.open(stem + ".reference.png") as reference:
        reference = reference.convert("RGB")
        deadline = time.monotonic() + 20
        stable = 0
        while True:
            frame = ImageGrab.grab(bbox=box).convert("RGB")
            if frame.size != (width, height):
                frame = frame.resize((width, height), Image.Resampling.LANCZOS)
            changed, _ = changed_pixels(reference, frame, CONFIGURATION["comparison"])
            stable = stable + 1 if changed == 0 else 0
            if stable >= 2:
                frame.save(stem + ".png")
                return
            if time.monotonic() >= deadline:
                frame.save(stem + ".uncropped.png")
                raise AssertionError(
                    f"Displayed browser viewport does not match its render: {stem}, "
                    f"{changed} pixels; geometry {geometry}"
                )
            time.sleep(0.1)


def compare(mode):
    output = ROOT / "website-test-results"
    runner = Screenshots(
        output, ROOT / "tests/website/goldens", mode, CONFIGURATION["comparison"]
    )
    for view in CONFIGURATION["viewports"]:
        for language in ("en", "ru"):
            for theme in ("light", "dark"):
                name = f"{view}-{theme}-{language}"
                directory = output / platform_name()
                with (
                    Image.open(directory / f"{name}.0.png") as first,
                    Image.open(directory / f"{name}.1.png") as repeat,
                ):
                    runner.compare(
                        {"id": name}, first.convert("RGB"), repeat.convert("RGB")
                    )
    runner.finish()


if __name__ == "__main__":
    if sys.argv[1] == "capture":
        capture(sys.argv[2])
    else:
        assert sys.argv[1] == "compare"
        compare(sys.argv[2])
