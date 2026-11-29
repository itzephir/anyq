#!/usr/bin/env python3
"""Minimal explicitly enabled versioned-protocol observer; Python is example tooling."""

import json
import sys

MAX_FRAME_BYTES = 16 * 1024 * 1024


def messages(stream):
    payload = bytearray()
    total = None
    while line := stream.readline(MAX_FRAME_BYTES + 2):
        if len(line) > MAX_FRAME_BYTES + 1 or not line.endswith(b"\n"):
            raise ValueError("Invalid or truncated host line")
        frame = json.loads(line)
        if frame["type"] == "chunk":
            if set(frame) != {"type", "offset", "total", "data"}:
                raise ValueError("Invalid chunk envelope")
            data = frame["data"].encode("utf-8")
            length = frame["total"]
            if (
                type(length) is not int
                or type(frame["offset"]) is not int
                or length <= MAX_FRAME_BYTES
                or (total is not None and total != length)
                or frame["offset"] != len(payload)
                or not data
                or len(payload) + len(data) > length
            ):
                raise ValueError("Invalid host chunk sequence")
            total = length
            payload.extend(data)
            if len(payload) < total:
                continue
            frame = json.loads(payload)
            if frame["type"] == "chunk":
                raise ValueError("Nested host chunks")
            payload.clear()
            total = None
        elif total is not None:
            raise ValueError("Interrupted host chunk sequence")
        yield frame
    if total is not None:
        raise ValueError("Truncated host message")


def send(frame):
    print(json.dumps(frame, separators=(",", ":")), flush=True)


def main():
    count = 0
    for frame in messages(sys.stdin.buffer):
        if frame["type"] == "hello":
            if frame["version"] != 3:
                raise ValueError("Incompatible plugin protocol")
            for key, value in frame["state"]["object"]:
                if key == "observed":
                    count = int(value["number"])
            send(
                {
                    "type": "hello",
                    "version": frame["version"],
                    "subscriptions": ["task.running"],
                    "capabilities": ["state"],
                }
            )
        elif frame["type"] == "event":
            count += 1
            send(
                {
                    "type": "ack",
                    "delivery_id": frame["delivery_id"],
                    "state": {"object": [["observed", {"number": str(count)}]]},
                    "timers": [],
                }
            )
        elif frame["type"] == "stop":
            return


if __name__ == "__main__":
    main()
