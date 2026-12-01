#!/usr/bin/env python3
"""Native SwiftUI acceptance and deterministic WindowServer screenshot verification."""

import argparse
import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PIL import ImageGrab

sys.path.insert(0, str(Path(__file__).resolve().parent / "desktop"))
from fixtures import Fixtures, queue_fingerprint, unavailable_observation
from native_session import NativeSession
from screenshots import Screenshots, changed_pixels


class Application:
    def __init__(self, bundle, directory, environment):
        self.directory = directory
        directory.mkdir(parents=True, exist_ok=True)
        self.identifier = 0
        self.log = (directory / "application.log").open("wb")
        self.process = subprocess.Popen(
            [str(bundle / "Contents/MacOS/anyq-macos")],
            env=environment
            | {
                "ANYQ_MACOS_TEST_CONTROL": str(directory),
                "ANYQ_PANEL_TEST_CLOCK": "1735732800000",
            },
            stdout=self.log,
            stderr=self.log,
        )
        try:
            self.wait(
                lambda value: value.get("state", {}).get("status") in ["live", "error"]
            )
        except BaseException:
            self.stop()
            raise

    def call(self, action="state", **values):
        self.identifier += 1
        request = self.directory / "request.json"
        temporary = request.with_suffix(".pending")
        temporary.write_text(
            json.dumps({"id": self.identifier, "action": action, **values})
        )
        temporary.replace(request)
        deadline = time.monotonic() + 20
        while True:
            assert self.process.poll() is None, (
                self.process.returncode,
                (self.directory / "application.log").read_text(),
            )
            response = self.directory / "response.json"
            if response.exists():
                value = json.loads(response.read_text())
                if value["id"] == self.identifier:
                    assert "error" not in value, value
                    return value
            assert time.monotonic() < deadline, (
                f"Native test transport timed out: {action}"
            )
            time.sleep(0.02)

    def wait(self, predicate, **values):
        deadline = time.monotonic() + 20
        while True:
            result = self.call(**values)
            if predicate(result):
                return result
            assert time.monotonic() < deadline, result
            time.sleep(0.05)

    def stop(self):
        if self.process.poll() is None:
            self.process.terminate()
        self.process.wait(timeout=20)
        self.log.close()


def click_identifier(native, application, identifier):
    rect = native.wait("ax-rect", pid=application.process.pid, identifier=identifier)
    native.call(
        "click", x=rect["x"] + rect["width"] / 2, y=rect["y"] + rect["height"] / 2
    )
    return rect


def grab(rect):
    image = ImageGrab.grab(
        bbox=(
            round(rect["x"]),
            round(rect["y"]),
            round(rect["x"] + rect["width"]),
            round(rect["y"] + rect["height"]),
        )
    ).convert("RGB")
    expected = (
        round(rect["width"] * rect["scale"]),
        round(rect["height"] * rect["scale"]),
    )
    # Pillow returns physical pixels on Retina; never resample the native image.
    assert image.size == expected, (image.size, expected, rect)
    return image


def capture(rect, comparison):
    deadline = time.monotonic() + 15
    previous = grab(rect)
    stable = 0
    while True:
        actual = grab(rect)
        changed, _ = changed_pixels(previous, actual, comparison)
        stable = stable + 1 if changed == 0 else 0
        if stable >= 3:
            return actual
        assert time.monotonic() < deadline, "Native view did not settle"
        previous = actual
        time.sleep(0.1)


def integration(application, native, fixtures, database, config):
    before = queue_fingerprint(database)
    owner = fixtures.call(["daemon", "status"], database)
    state = application.call()["state"]
    assert state["snapshot"] == config["fixtures"]["primary"]["expected_snapshot"]
    application.call("configure", width=900, height=600, topic=None)
    click_identifier(native, application, "topic-cpu")
    application.wait(lambda value: value["topic"] == "cpu")
    search = click_identifier(native, application, "task-search")
    native.call("type", text="release")
    application.wait(lambda value: value["task_search"] == "release")
    native.key("select-all")
    native.call("type", text="build-ui")
    application.wait(lambda value: value["task_search"] == "build-ui")
    click_identifier(native, application, "task-1")
    application.wait(lambda value: value["task"] == 1)
    after = native.wait(
        "ax-rect", pid=application.process.pid, identifier="task-search"
    )
    assert after == search, (search, after)
    application.call("configure", width=390, height=600, topic="cpu", task=1)
    native.wait("ax-rect", pid=application.process.pid, identifier="topic-picker")
    application.call("close_main")
    application.wait(lambda value: value["main"] is None)
    native.click_tray(application.process.pid)
    application.wait(lambda value: value["popover"])
    native.key("escape")
    application.wait(lambda value: not value["popover"])
    native.click_tray(application.process.pid)
    application.wait(lambda value: value["popover"])
    native.call("click", x=40, y=450)
    application.wait(lambda value: not value["popover"])
    native.click_tray(application.process.pid, right=True)
    native.wait("menu-open", pid=application.process.pid)
    native.key("escape")
    application.call("show_settings")
    click_identifier(native, application, "automatic-source")
    click_identifier(native, application, "choose-database")
    native.key("go")
    native.call("type", text=str(database))
    native.key("enter")
    native.key("enter")
    click_identifier(native, application, "save-preferences")
    application.wait(
        lambda value: value["settings"] is None
        and value["state"]["preferences"]["database_override"] is not None
    )
    preferences = fixtures.home / ".anyq/panel.toml"
    assert str(database) in preferences.read_text()
    application.call("show_main")
    with unavailable_observation(database):
        application.call("refresh")
        application.wait(lambda value: value["state"]["status"] == "stale")
    application.call("refresh")
    application.wait(lambda value: value["state"]["status"] == "live")
    assert queue_fingerprint(database) == before
    assert fixtures.call(["daemon", "status"], database) == owner
    (fixtures.home.parent / "integration.json").write_text(
        json.dumps(
            {
                "native_search": True,
                "details": True,
                "stable_geometry": True,
                "narrow": True,
                "left_click": True,
                "escape": True,
                "click_away": True,
                "right_menu": True,
                "file_picker_and_save": True,
                "stale_recovery": True,
                "owner_preserved": owner,
            },
            indent=2,
        )
    )


def run(options):
    assert sys.platform == "darwin"
    output = options.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    configuration = json.loads(Path("tests/desktop/config.json").read_text())
    visual = json.loads(Path("tests/native-macos/config.json").read_text())
    configuration["fixtures"].update(visual["fixtures"])
    screenshots = Screenshots(
        output, options.goldens.resolve(), options.mode, visual["comparison"]
    )
    native = NativeSession(output)
    capabilities = native.call("capabilities")
    assert capabilities["input"] and capabilities["capture"], capabilities
    try:
        for index, case in enumerate(visual["cases"]):
            captures = []
            for repetition in range(2):
                home = output / "fixture"
                if home.exists():
                    shutil.rmtree(home)
                fixtures = Fixtures(options.cli.resolve(), home, configuration)
                application = None
                try:
                    database = fixtures.create(case.get("fixture", "primary"))
                    fixtures.environment["ANYQ_DB"] = str(database)
                    preference = home / ".anyq/panel.toml"
                    preference.parent.mkdir(parents=True, exist_ok=True)
                    preference.write_text(
                        f'theme = "{case["theme"]}"\nlanguage = "{case["language"]}"\n'
                    )
                    application = Application(
                        options.app.resolve(), output / "control", fixtures.environment
                    )
                    if index == 0 and repetition == 0:
                        integration(
                            application, native, fixtures, database, configuration
                        )
                        application.call(
                            "save_preferences",
                            theme=case["theme"],
                            language=case["language"],
                        )
                    application.call(
                        "configure",
                        width=case["viewport"][0],
                        height=case["viewport"][1],
                        topic=case["topic"],
                        task=case["task"],
                    )
                    application.wait(
                        lambda value: value["topic"] == case["topic"]
                        and value["task"] == case["task"]
                    )
                    if case["surface"] == "compact":
                        application.call("close_main")
                        native.click_tray(application.process.pid)
                        application.wait(lambda value: value["popover"])
                    elif case["surface"] == "settings":
                        application.call("show_settings")
                        native.wait(
                            "ax-rect",
                            pid=application.process.pid,
                            identifier="launch-at-login",
                        )
                    result = application.call()
                    rect = result[
                        {"main": "main", "settings": "settings", "compact": "compact"}[
                            case["surface"]
                        ]
                    ]
                    assert rect is not None
                    if case["surface"] == "compact":
                        assert rect["width"] == 320
                        assert rect["height"] == result["compact_size"]["height"]
                        assert 100 < rect["height"] <= case.get("max_height", 340), rect
                    # Keep the cursor outside every captured surface.
                    native.call("click", x=40, y=750) if case[
                        "surface"
                    ] != "compact" else None
                    if case["surface"] != "compact":
                        native.wait("focus", pid=application.process.pid)
                    actual = capture(rect, visual["comparison"])
                    suffix = "actual" if repetition == 0 else "repeat"
                    actual.save(screenshots.output / f"{case['id']}.{suffix}.png")
                    (screenshots.output / f"{case['id']}.{suffix}.json").write_text(
                        json.dumps(result, indent=2)
                    )
                    captures.append(actual)
                finally:
                    if application:
                        application.stop()
                    fixtures.stop()
            screenshots.compare(case, *captures)
            print(
                f"Native SwiftUI {case['id']}: two independent captures compared",
                flush=True,
            )
        screenshots.finish()
    finally:
        native.stop()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", type=Path, required=True)
    parser.add_argument("--app", type=Path, required=True)
    parser.add_argument(
        "--output", type=Path, default=Path("native-macos-test-results")
    )
    parser.add_argument(
        "--goldens", type=Path, default=Path("tests/native-macos/goldens")
    )
    parser.add_argument("--mode", choices=["verify", "generate"], default="verify")
    run(parser.parse_args())
