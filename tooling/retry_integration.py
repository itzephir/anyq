"""Run one integration-test command with at most three total attempts."""

import argparse
import shlex
import subprocess
import sys
from pathlib import Path

MAX_ATTEMPTS = 3
INTERRUPTED_STATUSES = {130, 143}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--artifacts", type=Path)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    arguments = parser.parse_args()
    command = arguments.command
    if command[:1] == ["--"]:
        command = command[1:]
    if not command:
        parser.error("a command is required after --")
    artifacts = arguments.artifacts.resolve() if arguments.artifacts else None
    if artifacts and Path.cwd().is_relative_to(artifacts):
        parser.error("artifacts must not contain the working directory")

    for attempt in range(1, MAX_ATTEMPTS + 1):
        print(
            f"Integration attempt {attempt}/{MAX_ATTEMPTS}: {shlex.join(command)}",
            flush=True,
        )

        try:
            status = subprocess.run(command, check=False).returncode
        except KeyboardInterrupt:
            status = 130

        if status == 0:
            return 0

        if artifacts and artifacts.exists():
            destination = artifacts.with_name(f"{artifacts.name}-attempt-{attempt}")
            if destination.exists():
                raise FileExistsError(f"Refusing to overwrite {destination}")
            artifacts.rename(destination)
            print(f"Failed attempt evidence: {destination}", flush=True)

        if status < 0:
            return 128 - status
        if status == 0xC000013A:
            return 130
        if status in INTERRUPTED_STATUSES:
            return status

        print(
            f"Integration attempt {attempt} failed with exit code {status}", flush=True
        )
        if attempt == MAX_ATTEMPTS:
            return status


if __name__ == "__main__":
    sys.exit(main())
