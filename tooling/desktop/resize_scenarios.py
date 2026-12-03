"""Verify delayed resizing against the real native window and rendered viewport."""

import json
import time
from concurrent.futures import ThreadPoolExecutor


def verify(driver, output):
    original = driver.call()["payload"]["viewport"]
    target = [original[0] - 40, original[1] - 40]
    gate = driver.directory / "resize-release"
    gate.unlink(missing_ok=True)

    def release_after_observations():
        deadline = time.monotonic() + 15
        try:
            while time.monotonic() < deadline:
                commands = [
                    json.loads(path.read_text(encoding="utf-8"))
                    for path in driver.directory.glob("command-*.json")
                ]
                resizes = [
                    command
                    for command in commands
                    if command.get("resize_gate") == gate.name
                ]
                if resizes:
                    assert len(resizes) == 1, (
                        "Resize was reissued before its native ack"
                    )
                    observations = []
                    for command in commands:
                        if command["id"] <= resizes[0]["id"]:
                            continue
                        response = driver.directory / f"response-{command['id']}.json"
                        if response.exists():
                            observations.append(
                                json.loads(response.read_text(encoding="utf-8"))
                            )
                    if len(observations) >= 4:
                        assert all(
                            response["payload"]["viewport"] == original
                            for response in observations
                        ), observations
                        return len(observations)
                assert driver.process.poll() is None, (
                    "Native client exited during resize"
                )
                time.sleep(0.02)
            raise AssertionError("Driver did not observe the deferred native resize")
        finally:
            gate.touch()

    try:
        with ThreadPoolExecutor(max_workers=1) as executor:
            released = executor.submit(release_after_observations)
            try:
                driver.resize(*target, resize_gate=gate.name)
                observations = released.result(timeout=20)
            finally:
                gate.touch()
        response = driver.call()
        actual = response["payload"]["viewport"]
        assert actual == target, actual
        output.parent.mkdir(parents=True, exist_ok=True)
        output.write_text(
            json.dumps(
                {
                    "old_viewport": original,
                    "viewport": actual,
                    "native": response["rect"],
                    "observations": observations,
                }
            ),
            encoding="utf-8",
        )
    finally:
        gate.touch()
        driver.resize(*original)
        gate.unlink(missing_ok=True)
