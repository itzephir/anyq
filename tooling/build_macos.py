#!/usr/bin/env python3
"""Build the native SwiftUI application and its bundled Rust observation helper."""

import argparse
import json
import plistlib
import shutil
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def run(*arguments, **kwargs):
    return subprocess.run(arguments, cwd=ROOT, check=True, **kwargs)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=Path("target/native-macos"))
    parser.add_argument("--test-hooks", action="store_true")
    arguments = parser.parse_args()
    output = arguments.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    cargo = [
        "cargo",
        "build",
        "--locked",
        "-p",
        "anyq",
        "-p",
        "anyq-macos-bridge",
        "--bins",
        "--release",
    ]
    if arguments.test_hooks:
        cargo += ["--features", "anyq-macos-bridge/integration-test-hooks"]
    run(*cargo)
    metadata = json.loads(
        subprocess.check_output(
            ["cargo", "metadata", "--format-version=1", "--no-deps"], cwd=ROOT
        )
    )
    rust = Path(metadata["target_directory"]) / "release"
    swift = [
        "swift",
        "build",
        "--package-path",
        str(ROOT / "apps/macos"),
        "--scratch-path",
        str(output / "swift"),
        "-c",
        "release",
        "-Xswiftc",
        "-warnings-as-errors",
    ]
    if arguments.test_hooks:
        swift += ["-Xswiftc", "-D", "-Xswiftc", "INTEGRATION_TEST_HOOKS"]
    run(*swift)
    binary_directory = Path(
        subprocess.check_output([*swift, "--show-bin-path"], text=True).strip()
    )
    application = output / "anyq.app"
    if application.exists():
        shutil.rmtree(application)
    contents = application / "Contents"
    executables = contents / "MacOS"
    resources = contents / "Resources"
    executables.mkdir(parents=True)
    (resources / "plugins").mkdir(parents=True)
    shutil.copy2(binary_directory / "anyq-macos", executables / "anyq-macos")
    shutil.copy2(rust / "anyq-panel-service", executables / "anyq-panel-service")
    for name in ["shell", "timeout"]:
        shutil.copy2(rust / f"anyq-{name}", resources / "plugins" / name)
    for name in [
        "ibm-plex-sans.ttf",
        "ibm-plex-mono.ttf",
        "anyq-light.svg",
        "anyq-dark.svg",
    ]:
        shutil.copy2(ROOT / "apps/desktop/ui/assets" / name, resources / name)
    shutil.copytree(ROOT / "apps/desktop/ui/assets/licenses", resources / "licenses")
    shutil.copy2(
        ROOT / "apps/desktop/icons/tray/24x24-template.png",
        resources / "tray-template.png",
    )
    shutil.copy2(ROOT / "apps/desktop/icons/icon.icns", resources / "icon.icns")
    info = {
        "CFBundleIdentifier": "com.itzephir.anyq.panel",
        "CFBundleExecutable": "anyq-macos",
        "CFBundleName": "anyq",
        "CFBundleDisplayName": "anyq",
        "CFBundlePackageType": "APPL",
        "CFBundleShortVersionString": "0.1.1",
        "CFBundleVersion": "1",
        "CFBundleIconFile": "icon.icns",
        "LSMinimumSystemVersion": "14.0",
        "LSApplicationCategoryType": "public.app-category.developer-tools",
        "NSHighResolutionCapable": True,
        "NSPrincipalClass": "NSApplication",
    }
    if not arguments.test_hooks:
        partial = output / "icon-info.plist"
        run(
            "xcrun",
            "actool",
            str(ROOT / "apps/desktop/icons/anyq.icon"),
            "--compile",
            str(resources),
            "--platform",
            "macosx",
            "--minimum-deployment-target",
            "14.0",
            "--app-icon",
            "anyq",
            "--output-partial-info-plist",
            str(partial),
            stdin=subprocess.DEVNULL,
        )
        info.update(plistlib.loads(partial.read_bytes()))
    (contents / "Info.plist").write_bytes(plistlib.dumps(info))
    for executable in [*executables.iterdir(), *(resources / "plugins").iterdir()]:
        run("codesign", "--force", "--sign", "-", "--timestamp=none", str(executable))
    run("codesign", "--force", "--sign", "-", "--timestamp=none", str(application))
    run("codesign", "--verify", "--deep", "--strict", str(application))
    if not arguments.test_hooks:
        from desktop.brand_icon import verify_macos_icon

        verify_macos_icon(application)
    print(f"Native application: {application}")


if __name__ == "__main__":
    main()
