#!/usr/bin/env python3
"""Use Ubuntu's primary archive instead of slow EC2 regional CI mirrors."""

import re
from pathlib import Path


def prepare_sources(directory):
    paths = [directory / "sources.list"]
    for extension in ("list", "sources"):
        paths.extend(sorted((directory / "sources.list.d").glob(f"*.{extension}")))

    for path in paths:
        if not path.is_file():
            continue

        original = path.read_text()
        updated = re.sub(
            r"https?://[a-z0-9.-]*ec2\.archive\.ubuntu\.com/ubuntu(?=/|\s|$)",
            "https://archive.ubuntu.com/ubuntu",
            original,
        )
        if updated != original:
            path.write_text(updated)
            print(f"Using Ubuntu's primary HTTPS archive in {path}", flush=True)


if __name__ == "__main__":
    prepare_sources(Path("/etc/apt"))
