"""Run one integration-test command with at most three total attempts."""

import argparse
import shlex
import subprocess
import sys

MAX_ATTEMPTS = 3
INTERRUPTED_STATUSES = {130, 143}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    command = parser.parse_args().command
    if command[:1] == ["--"]:
        command = command[1:]
    if not command:
        parser.error("a command is required after --")

    for attempt in range(1, MAX_ATTEMPTS + 1):
        print(
            f"Integration attempt {attempt}/{MAX_ATTEMPTS}: {shlex.join(command)}",
            flush=True,
        )

        try:
            status = subprocess.run(command, check=False).returncode
        except KeyboardInterrupt:
            return 130

        if status == 0:
            return 0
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
