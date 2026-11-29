"""Verify the standalone Python observer against real chunked daemon delivery."""

import io
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "examples"))
from install_observer import install
from observer import MAX_FRAME_BYTES, messages

ROOT = Path(__file__).resolve().parents[1]


class ObserverProtocolTests(unittest.TestCase):
    def test_invalid_and_truncated_sequences_are_rejected(self):
        first = {
            "type": "chunk",
            "offset": 0,
            "total": MAX_FRAME_BYTES + 1,
            "data": "x",
        }
        for frames in (
            [first],
            [first, first],
            [first, {"type": "stop"}],
            [{**first, "offset": 1}],
            [{**first, "data": ""}],
        ):
            with self.subTest(frames=frames):
                stream = io.BytesIO(
                    b"".join(json.dumps(frame).encode() + b"\n" for frame in frames)
                )
                with self.assertRaises(ValueError):
                    list(messages(stream))

    def test_large_delivery_and_restart_preserve_observer_progress(self):
        cli = ROOT / "target/debug" / ("anyq.exe" if os.name == "nt" else "anyq")
        with tempfile.TemporaryDirectory(prefix="anyq-observer-protocol-") as directory:
            root = Path(directory)
            environment = dict(
                os.environ,
                HOME=directory,
                USERPROFILE=directory,
                ANYQ_DB=str(root / "queue.db"),
            )

            def call(*arguments):
                result = subprocess.run(
                    [str(cli), *arguments],
                    env=environment,
                    capture_output=True,
                    text=True,
                    timeout=45,
                )
                self.assertEqual(result.returncode, 0, (arguments, result.stderr))
                return result.stdout

            def wait(condition):
                deadline = time.monotonic() + 30
                while not condition():
                    self.assertLess(
                        time.monotonic(), deadline, "Observer did not make progress"
                    )
                    time.sleep(0.02)

            def status():
                return json.loads(call("plugin", "status", "observer"))

            def observed():
                state = dict(json.loads(call("plugin", "state", "observer"))["object"])
                return int(state.get("observed", {"number": "0"})["number"])

            try:
                call("daemon", "start")
                metadata = root / "topic.json"
                metadata.write_text(
                    json.dumps({"padding": "x" * 980_000}), encoding="utf-8"
                )
                topics = [f"large{index}" for index in range(18)]
                for topic in topics:
                    call("topic", "create", topic)
                arguments = ["task", "create", "large", "--stop"]
                for topic in topics:
                    arguments.extend(["-t", topic])
                call(*arguments)
                for topic in topics:
                    call("topic", topic, "metafile", str(metadata))
                call("topic", "create", "small", "--capacity", "2")
                install(root, sys.executable, ROOT / "examples/observer.py")
                call("plugin", "enable", "observer")
                wait(lambda: status()["running"])

                call("task", "start", "large")
                wait(lambda: observed() == 1)
                call("task", "create", "later", "-t", "small")
                wait(lambda: observed() == 2 and status()["lag"] == 0)
                call("daemon", "stop")
                call("daemon", "start")
                wait(lambda: status()["running"])
                call("task", "create", "after-restart", "-t", "small")
                wait(lambda: observed() == 3 and status()["lag"] == 0)

                self.assertEqual(status()["failures"], 0)
            finally:
                call("daemon", "stop")


if __name__ == "__main__":
    unittest.main()
