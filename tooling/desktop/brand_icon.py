"""Verify the signed native catalog contains both authored logo palettes."""

import json
import plistlib
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path


def verify_macos_icon(application):
    application = Path(application)
    info = plistlib.loads((application / "Contents/Info.plist").read_bytes())
    name = info.get("CFBundleIconName")
    catalog = application / "Contents/Resources/Assets.car"
    assert name and catalog.is_file(), "Missing adaptive macOS application icon"
    items = json.loads(
        subprocess.check_output(
            ["xcrun", "assetutil", "--info", str(catalog)], text=True
        )
    )
    colors = {
        item["Name"]: item["Color components"]
        for item in items
        if item.get("AssetType") == "Color"
    }
    source = ET.parse(Path(__file__).resolve().parents[2] / "branding/anyq.svg")
    shape_digests = []

    for theme, appearance in (
        ("light", "NSAppearanceNameAqua"),
        ("dark", "NSAppearanceNameDarkAqua"),
    ):
        stack = next(
            item
            for item in items
            if item.get("AssetType") == "IconImageStack"
            and item.get("Name") == name
            and item.get("Appearance") == appearance
        )
        group = next(
            item
            for item in items
            if item.get("AssetType") == "IconGroup"
            and item.get("Name", "").startswith(name + "/")
            and item.get("Appearance") == appearance
        )
        assert len(group["Layers"]) == 1, "The queue mark must remain one shared layer"
        layer = group["Layers"][0]
        background = next(
            item["Color components"]
            for item in stack["Layers"]
            if item.get("AssetType") == "Color"
        )
        foreground = colors[layer["LayerGradientColorName"]]
        for key, actual in (("tile", background), ("mark", foreground)):
            element = source.find(f".//*[@id='{key}']")
            expected = element.get("data-light-fill" if theme == "light" else "fill")
            channels = [
                int(expected[index : index + 2], 16) / 255 for index in (1, 3, 5)
            ]
            assert len(actual) == 4 and abs(actual[3] - 1) < 0.001
            assert all(
                abs(left - right) < 0.001 for left, right in zip(actual, channels)
            ), (theme, key, actual, channels)
        shape_digests.append(layer["SHA1Digest"])

    assert shape_digests[0] == shape_digests[1], (
        "Icon appearances changed mark geometry"
    )
    print("Verified native macOS light/dark icon palettes and shared geometry")
