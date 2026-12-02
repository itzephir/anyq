#!/usr/bin/env python3
"""Exercise the real native-panel helper against isolated CLI-created daemons."""

import argparse
import json
import queue
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "desktop"))
from fixtures import Fixtures, queue_fingerprint, same_source_path


class Bridge:
    def __init__(self, executable, environment):
        self.process = subprocess.Popen(
            [str(executable)],
            env=environment,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
        )
        self.messages = queue.Queue()
        self.identifier = 0
        self.state = None
        threading.Thread(target=self.read, daemon=True).start()

    def read(self):
        for line in self.process.stdout:
            self.messages.put(json.loads(line))
        self.messages.put({"exited": True})

    def wait(self, predicate):
        deadline = time.monotonic() + 20
        while True:
            message = self.messages.get(timeout=max(0.01, deadline - time.monotonic()))
            assert not message.get("exited"), self.process.stderr.read()
            if message.get("event") == "state":
                self.state = message["value"]
            if predicate(message):
                return message
            assert time.monotonic() < deadline, message

    def call(self, action, **values):
        self.identifier += 1
        self.process.stdin.write(
            json.dumps({"id": self.identifier, "request": {"action": action, **values}})
            + "\n"
        )
        self.process.stdin.flush()
        return self.wait(lambda message: message.get("id") == self.identifier)

    def live(self, predicate=lambda state: True):
        return self.wait(
            lambda message: message.get("event") == "state"
            and message["value"]["status"] == "live"
            and predicate(message["value"])
        )["value"]

    def close(self):
        if not self.process.stdin.closed:
            self.process.stdin.close()
        try:
            assert self.process.wait(timeout=15) == 0, self.process.stderr.read()
        finally:
            if self.process.poll() is None:
                self.process.kill()
                self.process.wait(timeout=5)


def run(cli, executable):
    configuration = json.loads(Path("tests/desktop/config.json").read_text())
    with tempfile.TemporaryDirectory(prefix="anyq-native-bridge-") as directory:
        fixtures = Fixtures(cli, directory, configuration)
        bridge = None
        try:
            primary = fixtures.create("primary")
            before = queue_fingerprint(primary)
            owner = fixtures.call(["daemon", "status"], primary)
            bridge = Bridge(executable, fixtures.environment)
            state = bridge.live()
            assert (
                state["snapshot"]
                == configuration["fixtures"]["primary"]["expected_snapshot"]
            )
            assert same_source_path(state["path"], primary)
            bridge.call("set_visible", visible=False)
            fixtures.call(["task", "complete", "build-ui"], primary)
            bridge.call("refresh")
            updated = bridge.live(
                lambda state: all(
                    task["name"] != "build-ui" for task in state["snapshot"]["tasks"]
                )
            )
            assert updated["snapshot"]["running"] == 2
            unchanged = queue_fingerprint(primary)
            preferences = {
                "database_override": str(Path(directory) / "missing.db"),
                "theme": "dark",
                "language": "ru",
            }
            reply = bridge.call("save_preferences", preferences=preferences)
            assert reply["value"]["snapshot"] is None
            assert reply["value"]["generation"] > state["generation"]
            missing = bridge.wait(
                lambda value: value.get("event") == "state"
                and value["value"]["status"] == "error"
            )["value"]
            assert missing["snapshot"] is None and missing["error_kind"] == "missing"
            assert not Path(preferences["database_override"]).exists()
            invalid = bridge.call(
                "save_preferences", preferences=preferences | {"theme": "invalid"}
            )
            assert "error" in invalid
            bridge.process.stdin.write('{"invalid":true}\n')
            bridge.process.stdin.flush()
            bridge.wait(lambda value: value.get("event") == "protocol_error")
            assert bridge.call("get_state")["value"]["preferences"] == preferences
            bridge.close()
            fixtures.call(["daemon", "stop"], primary)
            deadline = time.monotonic() + 15
            while fixtures.call(["daemon", "status"], primary).startswith(
                "daemon is running"
            ):
                assert time.monotonic() < deadline
                time.sleep(0.02)
            bridge = Bridge(executable, fixtures.environment)
            persisted = bridge.wait(lambda value: value.get("event") == "state")[
                "value"
            ]
            assert persisted["preferences"] == preferences
            owner = fixtures.call(["daemon", "status"], primary)
            assert owner.startswith("daemon is running"), owner
            assert not Path(preferences["database_override"]).exists()
            reply = bridge.call(
                "save_preferences",
                preferences={
                    "database_override": None,
                    "theme": "light",
                    "language": "en",
                },
            )
            assert "error" not in reply
            bridge.live()
            bridge.close()
            bridge = None
            for malformed in ["x" * 65_537 + "\n", '{"id":']:
                rejected = subprocess.run(
                    [str(executable)],
                    input=malformed,
                    env=fixtures.environment,
                    capture_output=True,
                    text=True,
                    timeout=20,
                )
                assert rejected.returncode != 0 and "framing" in rejected.stderr, (
                    rejected
                )
            assert fixtures.call(["daemon", "status"], primary) == owner
            assert queue_fingerprint(primary) == unchanged and before != unchanged
            print(
                "Real helper: snapshots, external updates, source isolation, persistence, framing and owner survival passed"
            )
        finally:
            if bridge is not None:
                bridge.close()
            fixtures.stop()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", type=Path, required=True)
    parser.add_argument("--helper", type=Path, required=True)
    options = parser.parse_args()
    run(options.cli.resolve(), options.helper.resolve())
