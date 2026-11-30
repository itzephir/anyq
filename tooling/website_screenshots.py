"""Compare headed-browser screen pixels using the native screenshot contract."""

import json
import sys
import time
from pathlib import Path

from desktop.native_session import NativeSession
from desktop.screenshots import Screenshots, changed_pixels, platform_name
from PIL import Image, ImageChops, ImageGrab, ImageStat

ROOT = Path(__file__).resolve().parents[1]
CONFIGURATION = json.loads((ROOT / "tests/website/config.json").read_text())


def display_scale(directory):
    if sys.platform != "darwin":
        return 1
    native = NativeSession(directory)
    try:
        monitors = native.call("monitors")
        assert len(monitors) == 1, monitors
        return monitors[0]["scale"]
    finally:
        native.stop()


def locate(reference, screen):
    # Locate the current render, never a golden. Chrome's outer metrics include
    # asymmetric native frame insets and can clamp narrow browser windows.
    background = reference.getpixel((0, 0))
    anchor = None
    for y in range(min(200, reference.height)):
        x = 0
        while x < reference.width:
            color = reference.getpixel((x, y))
            end = x + 1
            while end < reference.width and reference.getpixel((end, y)) == color:
                end += 1
            if (
                end - x >= 6
                and sum(abs(a - b) for a, b in zip(color, background)) > 150
            ):
                anchor = (x, y, bytes(color) * (end - x))
                break
            x = end
        if anchor:
            break
    assert anchor, "The current render has no identifiable foreground anchor"

    ax, ay, needle = anchor
    data = screen.tobytes()
    candidates = set()
    offset = 0
    while (offset := data.find(needle, offset)) >= 0:
        if offset % 3 == 0:
            pixel = offset // 3
            x, y = pixel % screen.width - ax, pixel // screen.width - ay
            if (
                0 <= x <= screen.width - reference.width
                and 0 <= y <= screen.height - reference.height
            ):
                candidates.add((x, y))
        offset += 1

    thumbnail = reference.resize((64, 64))
    ranked = []
    for x, y in candidates:
        frame = screen.crop((x, y, x + reference.width, y + reference.height))
        score = sum(
            ImageStat.Stat(
                ImageChops.difference(thumbnail, frame.resize((64, 64)))
            ).mean
        )
        ranked.append((score, x, y, frame))
    for _, x, y, frame in sorted(ranked, key=lambda item: item[:3])[:8]:
        if not ImageChops.difference(reference, frame).getbbox():
            return frame, (x, y)
        changed, _ = changed_pixels(reference, frame, CONFIGURATION["comparison"])
        if changed == 0:
            return frame, (x, y)
    return None, None


def capture(stem):
    geometry = json.loads(Path(stem + ".json").read_text())
    with Image.open(stem + ".reference.png") as reference:
        reference = reference.convert("RGB")
        scale = geometry["scale"]
        assert reference.size == (
            round(geometry["capture"]["width"] * scale),
            round(geometry["capture"]["height"] * scale),
        )
        deadline = time.monotonic() + 20
        stable = 0
        while True:
            screen = ImageGrab.grab().convert("RGB")
            frame, position = locate(reference, screen)
            stable = stable + 1 if frame is not None else 0
            if stable >= 2:
                frame.save(stem + ".png")
                geometry["capture_position"] = position
                geometry["capture_pixels"] = frame.size
                Path(stem + ".json").write_text(json.dumps(geometry))
                return
            if time.monotonic() >= deadline:
                screen.save(stem + ".uncropped.png")
                raise AssertionError(
                    f"Displayed browser viewport does not match its render: {stem}, "
                    f"screen {screen.size}; geometry {geometry}"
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
    if sys.argv[1] == "scale":
        print(display_scale(sys.argv[2]))
    elif sys.argv[1] == "capture":
        capture(sys.argv[2])
    else:
        assert sys.argv[1] == "compare"
        compare(sys.argv[2])
