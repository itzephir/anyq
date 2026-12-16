#!/usr/bin/env python3
"""Native SwiftUI acceptance and deterministic WindowServer screenshot verification."""

import argparse
import json
import os
import shutil
import signal
import subprocess
import sys
import time
import traceback
from pathlib import Path

from PIL import ImageGrab

sys.path.insert(0, str(Path(__file__).resolve().parent / "desktop"))
from fixtures import Fixtures, queue_fingerprint, unavailable_observation
from native_session import NativeSession, window_precedes
from screenshots import Screenshots, changed_pixels


class Application:
    def __init__(
        self,
        bundle,
        directory,
        environment,
        clock_ms=1735732800000,
        backdrop_rgb="e6e9ed",
    ):
        self.directory = directory
        directory.mkdir(parents=True, exist_ok=True)
        for name in ["request.json", "request.pending", "response.json"]:
            (directory / name).unlink(missing_ok=True)
        self.identifier = 0
        self.log = (directory / "application.log").open("wb")
        self.process = subprocess.Popen(
            [str(bundle / "Contents/MacOS/anyq-macos")],
            env=environment
            | {
                "ANYQ_MACOS_TEST_CONTROL": str(directory),
                "ANYQ_PANEL_TEST_CLOCK": str(clock_ms),
                "ANYQ_MACOS_TEST_BACKDROP": backdrop_rgb,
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


def click_center(native, rect):
    native.call(
        "click", x=rect["x"] + rect["width"] / 2, y=rect["y"] + rect["height"] / 2
    )


def click_identifier(native, application, identifier, role=None):
    rect = native.wait(
        "ax-rect",
        pid=application.process.pid,
        identifier=identifier,
        **({"role": role} if role else {}),
    )
    click_center(native, rect)
    return rect


def grab(rect, inset):
    image = ImageGrab.grab(
        bbox=(
            round(rect["x"] + inset),
            round(rect["y"] + inset),
            round(rect["x"] + rect["width"] - inset),
            round(rect["y"] + rect["height"] - inset),
        )
    ).convert("RGB")
    expected = (
        round((rect["width"] - 2 * inset) * rect["scale"]),
        round((rect["height"] - 2 * inset) * rect["scale"]),
    )
    # Pillow returns physical pixels on Retina; never resample the native image.
    assert image.size == expected, (image.size, expected, rect)
    return image


def capture(rect, comparison, inset):
    deadline = time.monotonic() + 15
    previous = grab(rect, inset)
    stable = 0
    while True:
        actual = grab(rect, inset)
        changed, _ = changed_pixels(previous, actual, comparison)
        stable = stable + 1 if changed == 0 else 0
        if stable >= 3:
            return actual
        assert time.monotonic() < deadline, "Native view did not settle"
        previous = actual
        time.sleep(0.1)


def compact_independence(application, native):
    def exercise(expected_visible, expected_minimized, cover=None):
        native.click_tray(application.process.pid)
        application.wait(lambda value: value["popover"] and value["active"])
        click_identifier(native, application, "compact-topic-cpu")
        native.key("enter")
        revision = application.call()["state"]["revision"]
        click_identifier(native, application, "compact-refresh", role="AXButton")
        result = application.wait(lambda value: value["state"]["revision"] > revision)
        assert result["popover"], result
        assert result["main_visible"] == expected_visible, result
        assert result["main_minimized"] == expected_minimized, result
        if cover:
            order = [window["handle"] for window in native.call("window-order")]
            assert order.index(cover["handle"]) < order.index(
                result["main_window_number"]
            ), order
        click_identifier(native, application, "compact-open-window", role="AXButton")
        opened = application.wait(
            lambda value: value["main"] is not None
            and not value["main_minimized"]
            and not value["popover"]
        )
        if cover:
            native.wait(
                "window-order",
                predicate=lambda windows: window_precedes(
                    windows, opened["main_window_number"], cover["handle"]
                ),
            )

    application.call("show_main")
    native.wait("focus", pid=application.process.pid)
    window = application.wait(
        lambda value: value["main"] and all(value["main_buttons"].values()),
        action="presentation",
    )
    click_center(native, window["main_buttons"]["close"])
    application.wait(lambda value: not value["main_visible"])
    exercise(False, False)
    window = application.call("presentation")
    click_center(native, window["main_buttons"]["minimize"])
    minimized = application.wait(lambda value: value["main_minimized"])
    exercise(minimized["main_visible"], True)
    cover = native.call("fixture-window", visible=True)
    try:
        main = application.call("presentation")["main_window_number"]
        native.wait(
            "window-order",
            predicate=lambda windows: window_precedes(windows, cover["handle"], main),
        )
        exercise(True, False, cover)
    finally:
        native.call("fixture-window", visible=False)


def status_item_gestures(application, native):
    interval = native.call("double-click-interval")
    evidence = []

    def assert_preserved(before, cover):
        # Negative gesture coverage spans two system double-click
        # intervals; poll throughout to catch delayed window restoration.
        deadline = time.monotonic() + 2 * interval
        while True:
            state = application.call("presentation")
            assert (
                state["main_presentation_count"] == before["main_presentation_count"]
            ), state
            assert state["main_visible"] == before["main_visible"], state
            assert state["main_minimized"] == before["main_minimized"], state
            if time.monotonic() >= deadline:
                break
            time.sleep(0.02)
        if cover:
            order = [window["handle"] for window in native.call("window-order")]
            assert order.index(cover["handle"]) < order.index(
                before["main_window_number"]
            ), order

    for mode, initially_open in (
        (mode, shown)
        for mode in ("closed", "menu-bar-only", "minimized", "background")
        for shown in (False, True)
    ):
        application.call("show_main")
        cover = None
        if mode == "closed":
            application.call("close_main")
        elif mode == "menu-bar-only":
            native.wait("focus", pid=application.process.pid)
            native.key("quit")
            application.wait(lambda value: not value["main_visible"])
        elif mode == "minimized":
            application.call("minimize_main")
            application.wait(lambda value: value["main_minimized"])
        else:
            cover = native.call("fixture-window", visible=True)
            application.wait(lambda value: not value["active"])
            main = application.call("presentation")["main_window_number"]
            native.wait(
                "window-order",
                predicate=lambda windows: window_precedes(
                    windows, cover["handle"], main
                ),
            )

        try:
            before = application.call("presentation")
            for expected_popover in (True, False):
                native.click_tray(application.process.pid)
                application.wait(lambda value: value["popover"] == expected_popover)
                assert_preserved(before, cover)

            native.click_tray(
                application.process.pid, double_click=True, click_interval=0.26
            )
            application.wait(lambda value: not value["popover"])
            assert_preserved(before, cover)

            native.click_tray(application.process.pid)
            application.wait(lambda value: value["popover"] and value["active"])
            native.key("escape")
            application.wait(lambda value: not value["popover"])
            assert_preserved(before, cover)

            native.click_tray(application.process.pid)
            application.wait(lambda value: value["popover"] and value["active"])
            native.click_tray(application.process.pid, right=True)
            native.wait("menu-open", pid=application.process.pid)
            native.key("escape")
            native.wait(
                "menu-open",
                pid=application.process.pid,
                predicate=lambda opened: not opened,
            )
            assert_preserved(before, cover)

            if initially_open:
                native.click_tray(application.process.pid)
                application.wait(lambda value: value["popover"] and value["active"])
                assert_preserved(before, cover)

            native.click_tray(application.process.pid, double_click=True)
            opened = application.wait(
                lambda value: value["main_visible"]
                and not value["main_minimized"]
                and not value["popover"]
                and value["status_click_count"] == 2,
                action="presentation",
            )
            assert opened["status_main_requested_in_handler"], opened
            assert opened["status_native_click_count"] == 1, opened
            assert native.call("application-state", pid=application.process.pid)[
                "regular"
            ]
            if cover:
                native.wait(
                    "window-order",
                    predicate=lambda windows: window_precedes(
                        windows, opened["main_window_number"], cover["handle"]
                    ),
                )
            native.click_tray(application.process.pid)
            next_single = application.wait(lambda value: value["popover"])
            assert (
                next_single["main_presentation_count"]
                == opened["main_presentation_count"]
            ), next_single
            native.key("escape")
            application.wait(lambda value: not value["popover"])
            evidence.append(
                {
                    "mode": mode,
                    "compact_initially_open": initially_open,
                    "single_clicks_preserved_main": True,
                    "deliberate_close_interval_ms": 260,
                    "deliberate_close_preserved_main": True,
                    "escape_preserved_main": True,
                    "context_menu_preserved_main": True,
                    "double_click_requested_in_handler": True,
                    "native_click_count_reset": True,
                    "next_single_click_opens_compact": True,
                    "dock_restored": True,
                }
            )
        finally:
            if cover:
                native.call("fixture-window", visible=False)

    return evidence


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
    helper = application.call("presentation")["helper_pid"]
    native.wait("focus", pid=application.process.pid)
    native.key("quit")
    closed = application.wait(lambda value: value["main"] is None)
    assert closed["helper_pid"] == helper
    assert native.call("application-state", pid=application.process.pid)["accessory"]
    assert fixtures.call(["daemon", "status"], database) == owner
    assert queue_fingerprint(database) == before
    native.click_tray(application.process.pid)
    application.wait(lambda value: value["popover"])
    native.key("escape")
    application.wait(lambda value: not value["popover"])
    # Own the outside-click target instead of relying on the runner's desktop.
    outside = native.call("fixture-window", visible=True)
    try:
        windows = native.wait(
            "windows",
            pid=outside["pid"],
            predicate=lambda windows: any(
                window["handle"] == outside["handle"] for window in windows
            ),
        )
        target = next(
            window for window in windows if window["handle"] == outside["handle"]
        )
        application.wait(lambda value: not value["active"])
        native.click_tray(application.process.pid)
        application.wait(lambda value: value["popover"] and value["active"])
        native.call("click", x=target["x"] + 30, y=target["y"] + target["height"] / 2)
        application.wait(lambda value: not value["popover"] and not value["active"])
        native.click_tray(application.process.pid, right=True)
        try:
            native.wait("menu-open", pid=application.process.pid)
        except Exception:
            (fixtures.home.parent / "menu-failure.json").write_text(
                json.dumps(application.call("presentation"), indent=2)
            )
            raise
        native.key("escape")
        native.wait(
            "menu-open",
            pid=application.process.pid,
            predicate=lambda opened: not opened,
        )
    finally:
        native.call("fixture-window", visible=False)
    compact_independence(application, native)
    gestures = status_item_gestures(application, native)
    (fixtures.home.parent / "status-item-gestures.json").write_text(
        json.dumps(gestures, indent=2)
    )
    application.call("show_settings")
    click_identifier(native, application, "automatic-source", role="AXCheckBox")
    click_identifier(native, application, "choose-database")
    application.wait(lambda value: value["file_picker"], action="presentation")
    native.key("go")
    application.wait(lambda value: value["picker_sheet"], action="presentation")
    native.wait("focused-input", pid=application.process.pid)
    native.key("select-all")
    native.call("type", text=str(database))
    native.wait(
        "focused-input",
        pid=application.process.pid,
        predicate=lambda field: field and field["value"] == str(database),
    )
    native.key("enter")
    application.wait(
        lambda value: value["file_picker"]
        and not value["picker_sheet"]
        and value["picker_key"]
        and str(database) in value["picker_urls"],
        action="presentation",
    )
    picker = application.call("presentation")
    confirm = native.wait(
        "focused-button", pid=application.process.pid, title=picker["picker_prompt"]
    )
    native.call(
        "click",
        x=confirm["x"] + confirm["width"] / 2,
        y=confirm["y"] + confirm["height"] / 2,
    )
    application.wait(lambda value: not value["file_picker"], action="presentation")
    click_identifier(native, application, "save-preferences", role="AXButton")
    application.wait(
        lambda value: value["settings"] is None
        and value["state"]["preferences"]["database_override"] is not None
    )
    registration = (
        fixtures.home / "Library/LaunchAgents/com.itzephir.anyq.autolaunch.plist"
    )
    registration.parent.mkdir(parents=True, exist_ok=True)
    registration.write_text("invalid native login registration")
    application.call("show_settings")
    application.wait(
        lambda value: value["autolaunch_error"] is not None, action="presentation"
    )
    repair = native.wait(
        "ax-rect",
        pid=application.process.pid,
        identifier="remove-login-registration",
        role="AXButton",
    )
    settings = application.call("presentation")["settings"]
    assert (
        settings["y"] <= repair["y"]
        and repair["y"] + repair["height"] <= settings["y"] + settings["height"]
    ), (settings, repair)
    click_identifier(native, application, "remove-login-registration", role="AXButton")
    application.wait(
        lambda value: value["autolaunch"] is False
        and value["autolaunch_error"] is None,
        action="presentation",
    )
    assert not registration.exists()
    application.call("close_settings")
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
                "compact_independent_closed_minimized_background": True,
                "compact_topics_and_return_informational": True,
                "explicit_open_window": True,
                "cmd_q_closes_window_hides_dock_keeps_helper": True,
                "file_picker_and_save": True,
                "stale_recovery": True,
                "owner_preserved": owner,
            },
            indent=2,
        )
    )


def run_integration(options, output, configuration, native):
    home = output / "integration-fixture"
    if home.exists():
        shutil.rmtree(home)
    fixtures = Fixtures(options.cli.resolve(), home, configuration)
    application = None
    try:
        database = fixtures.create("primary")
        application = Application(
            options.app.resolve(),
            output / "integration-control",
            fixtures.environment,
            clock_ms=configuration["clock_ms"],
        )
        integration(application, native, fixtures, database, configuration)
        unicode_database = fixtures.create("unicode_names")
        before = queue_fingerprint(unicode_database)
        application.call(
            "save_preferences",
            database_override=str(unicode_database),
            theme="light",
            language="en",
        )
        application.wait(
            lambda value: value["state"]["status"] == "live"
            and value["state"]["path"] == str(unicode_database)
        )
        for name, sequence in [("caf\u00e9", 1), ("cafe\u0301", 2)]:
            application.call("configure", width=900, height=600, topic=name)
            application.wait(
                lambda value: value["topic"] == name
                and value["visible_tasks"] == [sequence]
            )
            native.wait(
                "ax-rect", pid=application.process.pid, identifier=f"task-{sequence}"
            )
            native.wait(
                "ax-rect",
                pid=application.process.pid,
                identifier=f"task-{3 - sequence}",
                predicate=lambda rect: rect is None,
            )
        helper = application.call("presentation")["helper_pid"]
        assert (
            Path(native.call("process-path", pid=helper)).name == "anyq-panel-service"
        )
        os.kill(helper, signal.SIGTERM)
        application.wait(
            lambda value: value["status"] == "stale", action="presentation"
        )
        click_identifier(native, application, "refresh", role="AXButton")
        application.wait(
            lambda value: value["status"] == "live" and value["helper_pid"] != helper,
            action="presentation",
        )
        assert application.call()["state"]["path"] == str(unicode_database)
        assert queue_fingerprint(unicode_database) == before
        (output / "unicode-identities.json").write_text(
            json.dumps({"distinct_utf8_topic_selection": True, "queue_unchanged": True})
        )
        owner = fixtures.call(["daemon", "status"], unicode_database)
        native.wait("focus", pid=application.process.pid)
        native.key("quit")
        application.wait(lambda value: not value["main_visible"])
        native.click_tray(application.process.pid)
        application.wait(lambda value: value["popover"] and value["active"])
        click_identifier(native, application, "compact-quit", role="AXButton")
        assert application.process.wait(timeout=20) == 0
        assert fixtures.call(["daemon", "status"], unicode_database) == owner
        assert queue_fingerprint(unicode_database) == before
        (output / "quit-lifecycle.json").write_text(
            json.dumps(
                {
                    "compact_quit_exits_client": True,
                    "owner_preserved": owner,
                    "queue_unchanged": True,
                },
                indent=2,
            )
        )
    finally:
        if application:
            application.stop()
        fixtures.stop()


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
    native = NativeSession(output, validate_status_item=True)
    capabilities = native.call("capabilities")
    assert capabilities["input"] and capabilities["capture"], capabilities
    failures = []
    try:
        try:
            run_integration(options, output, configuration, native)
        except Exception as error:
            failures.append(f"Native interaction failed: {error}")
            print(failures[-1], file=sys.stderr, flush=True)
            (output / "integration-failure.txt").write_text(traceback.format_exc())
            raise
        for case in visual["cases"]:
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
                    if case.get("login_error"):
                        registration = (
                            home
                            / "Library/LaunchAgents/com.itzephir.anyq.autolaunch.plist"
                        )
                        registration.parent.mkdir(parents=True, exist_ok=True)
                        registration.write_text("invalid native login registration")
                    # The initial pointer is part of each clean fixture: a view
                    # created beneath the previous run's cursor can inherit hover.
                    pointer = dict(zip(("x", "y"), visual["cursor"], strict=True))
                    native.call("move", **pointer)
                    native.wait(
                        "cursor-position", predicate=lambda point: point == pointer
                    )
                    application = Application(
                        options.app.resolve(),
                        output / "control",
                        fixtures.environment,
                        clock_ms=visual["clock_ms"],
                        backdrop_rgb=visual["backdrop_rgb"],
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
                        and [value["main"]["width"], value["main"]["height"]]
                        == case["viewport"]
                    )
                    if case.get("open_with_status_double_click"):
                        native.wait("focus", pid=application.process.pid)
                        native.key("quit")
                        application.wait(lambda value: not value["main_visible"])
                        assert native.call(
                            "application-state", pid=application.process.pid
                        )["accessory"]
                        native.click_tray(application.process.pid, double_click=True)
                        opened = application.wait(
                            lambda value: value["main_visible"]
                            and not value["popover"]
                            and value["status_click_count"] == 2,
                            action="presentation",
                        )
                        assert opened["status_main_requested_in_handler"], opened
                        assert opened["status_native_click_count"] == 1, opened
                        assert native.call(
                            "application-state", pid=application.process.pid
                        )["regular"]
                    if case["surface"] == "compact":
                        application.call("close_main")
                        application.call("toggle_compact")
                        application.wait(lambda value: value["popover"])
                    elif case["surface"] == "settings":
                        application.call("show_settings")
                        native.wait(
                            "ax-rect",
                            pid=application.process.pid,
                            identifier="launch-at-login",
                        )
                        if case.get("login_error"):
                            application.wait(
                                lambda value: value["autolaunch_error"] is not None,
                                action="presentation",
                            )
                            native.wait(
                                "ax-rect",
                                pid=application.process.pid,
                                identifier="remove-login-registration",
                                role="AXButton",
                            )
                    if case.get("scroll") == "bottom":
                        application.call("scroll_bottom")
                    result = application.call()
                    rect = result[
                        {"main": "main", "settings": "settings", "compact": "compact"}[
                            case["surface"]
                        ]
                    ]
                    assert rect is not None
                    assert rect["scale"] == visual["native_scale"], rect
                    if case["surface"] == "compact":
                        assert rect["width"] == 320
                        assert rect["height"] == result["compact_size"]["height"]
                        assert 100 < rect["height"] <= case.get("max_height", 340), rect
                        quit_button = native.wait(
                            "ax-rect",
                            pid=application.process.pid,
                            identifier="compact-quit",
                            role="AXButton",
                        )
                        assert all(
                            rect[axis] <= quit_button[axis]
                            and quit_button[axis] + quit_button[size]
                            <= rect[axis] + rect[size]
                            for axis, size in (("x", "width"), ("y", "height"))
                        ), (rect, quit_button)
                    native.call("move", **pointer)
                    application.call("clear_focus")
                    identifier = (
                        case.get("capture_anchor")
                        or {
                            "main": "refresh",
                            "compact": "compact-open-window",
                            "settings": "save-preferences",
                        }[case["surface"]]
                    )
                    control = native.wait(
                        "ax-rect",
                        pid=application.process.pid,
                        identifier=identifier,
                        role="AXButton",
                    )
                    inset = visual["capture_inset"]
                    if case["surface"] == "main":
                        for button in result["main_buttons"].values():
                            assert button and (
                                rect["x"] + inset <= button["x"]
                                and button["x"] + button["width"]
                                <= rect["x"] + rect["width"] - inset
                                and rect["y"] + inset <= button["y"]
                                and button["y"] + button["height"] <= control["y"]
                            ), (rect, button, control)
                    assert (
                        rect["x"] + inset <= control["x"]
                        and rect["y"] + inset <= control["y"]
                    ), (rect, control)
                    assert (
                        control["x"] + control["width"]
                        <= rect["x"] + rect["width"] - inset
                        and control["y"] + control["height"]
                        <= rect["y"] + rect["height"] - inset
                    ), (rect, control)
                    if case.get("context_menu"):
                        assert case["context_menu"] == {
                            "selection": "none",
                            "pointer": "status-item",
                        }
                        native.click_tray(application.process.pid, right=True)
                        native.wait("menu-open", pid=application.process.pid)
                        windows = native.wait(
                            "windows",
                            pid=application.process.pid,
                            predicate=lambda windows: any(
                                window["layer"] >= 100
                                and window["width"] > 100
                                and window["height"] > 50
                                for window in windows
                            ),
                        )
                        menu = next(
                            window
                            for window in windows
                            if window["layer"] >= 100
                            and window["width"] > 100
                            and window["height"] > 50
                        )
                        rect = {
                            key: menu[key] for key in ("x", "y", "width", "height")
                        } | {"scale": visual["native_scale"]}
                        result["context_menu"] = rect | case["context_menu"]
                    actual = capture(rect, visual["comparison"], inset)
                    if case.get("context_menu"):
                        native.key("escape")
                        native.wait(
                            "menu-open",
                            pid=application.process.pid,
                            predicate=lambda opened: not opened,
                        )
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
        try:
            screenshots.finish()
        except AssertionError as error:
            failures.append(str(error))
        if failures:
            raise AssertionError("\n".join(failures))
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
