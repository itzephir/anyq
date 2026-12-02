#!/usr/bin/env python3
"""Install/reinstall the production SwiftUI bundle while its retained owner survives."""

import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "desktop"))
from brand_icon import verify_macos_icon
from fixtures import Fixtures, queue_fingerprint
from native_session import NativeSession, window_precedes


def run(options):
    output = Path("native-macos-package-results").resolve()
    output.mkdir(parents=True, exist_ok=True)
    native = NativeSession(output, validate_status_item=True)
    config = json.loads(Path("tests/desktop/config.json").read_text())
    evidence = []
    try:
        with tempfile.TemporaryDirectory(prefix="anyq-native-package-") as directory:
            fixtures = Fixtures(options.cli.resolve(), Path(directory) / "home", config)
            application = None
            try:
                database = fixtures.create("primary")
                before = queue_fingerprint(database)
                fixtures.call(["daemon", "stop"], database)
                deadline = time.monotonic() + 20
                while "running" in fixtures.call(["daemon", "status"], database):
                    assert time.monotonic() < deadline
                    time.sleep(0.05)
                owner_status = None
                for cycle in range(2):
                    installation = Path(directory) / "Applications/anyq.app"
                    installation.parent.mkdir(exist_ok=True)
                    shutil.copytree(options.app.resolve(), installation)
                    subprocess.run(
                        [
                            "codesign",
                            "--verify",
                            "--deep",
                            "--strict",
                            str(installation),
                        ],
                        check=True,
                    )
                    verify_macos_icon(installation)
                    assert (
                        b"ANYQ_MACOS_TEST_CONTROL"
                        not in (installation / "Contents/MacOS/anyq-macos").read_bytes()
                    )
                    log = (output / f"cycle-{cycle}.log").open("wb")
                    application = subprocess.Popen(
                        [str(installation / "Contents/MacOS/anyq-macos")],
                        env=fixtures.environment,
                        stdout=log,
                        stderr=log,
                    )
                    native.wait(
                        "windows",
                        predicate=lambda windows: any(
                            window["width"] > 500 for window in windows
                        ),
                        pid=application.pid,
                    )
                    deadline = time.monotonic() + 20
                    while "running" not in (
                        status := fixtures.call(["daemon", "status"], database)
                    ):
                        assert time.monotonic() < deadline
                        time.sleep(0.05)
                    if owner_status is None:
                        owner_status = status
                        match = re.fullmatch(r"daemon is running \(pid (\d+)\)", status)
                        assert match, status
                        owner_path = native.call("process-path", pid=int(match[1]))
                        assert str(fixtures.home / ".anyq/owners") in owner_path, (
                            owner_path
                        )
                        assert owner_path.endswith("/anyq-owner"), owner_path
                    assert status == owner_status
                    native.wait("focus", pid=application.pid)
                    native.key("quit")
                    native.wait(
                        "windows",
                        pid=application.pid,
                        predicate=lambda windows: not any(
                            window["width"] > 500 for window in windows
                        ),
                    )
                    assert application.poll() is None
                    assert native.call("application-state", pid=application.pid)[
                        "accessory"
                    ]
                    assert fixtures.call(["daemon", "status"], database) == owner_status
                    assert queue_fingerprint(database) == before
                    # The timing fixture starts from a rendered popover, not a cold
                    # SwiftUI presentation that may still be opening after both presses.
                    native.click_tray(application.pid)
                    native.wait(
                        "ax-rect", pid=application.pid, identifier="compact-open-window"
                    )
                    native.wait(
                        "windows",
                        pid=application.pid,
                        predicate=lambda windows: any(
                            280 < window["width"] < 450 and window["height"] > 100
                            for window in windows
                        ),
                    )
                    native.key("escape")
                    native.wait(
                        "ax-rect",
                        pid=application.pid,
                        identifier="compact-open-window",
                        predicate=lambda rect: rect is None,
                    )
                    native.wait(
                        "windows",
                        pid=application.pid,
                        predicate=lambda windows: not any(
                            280 < window["width"] < 450 and window["height"] > 100
                            for window in windows
                        ),
                    )
                    native.click_tray(
                        application.pid, double_click=True, click_interval=0.26
                    )
                    deadline = time.monotonic() + 2 * native.call(
                        "double-click-interval"
                    )
                    while True:
                        windows = native.call("windows", pid=application.pid)
                        assert not any(window["width"] > 500 for window in windows), (
                            windows
                        )
                        if time.monotonic() >= deadline:
                            assert not any(
                                window["width"] > 280 and window["height"] > 100
                                for window in windows
                            ), windows
                            break
                        time.sleep(0.02)
                    assert native.call("application-state", pid=application.pid)[
                        "accessory"
                    ]
                    tray = native.click_tray(application.pid)
                    native.wait(
                        "ax-rect", pid=application.pid, identifier="compact-open-window"
                    )
                    windows = native.wait(
                        "windows",
                        pid=application.pid,
                        predicate=lambda windows: any(
                            280 < window["width"] < 450 and window["height"] > 100
                            for window in windows
                        ),
                    )
                    compact = next(
                        window
                        for window in windows
                        if 280 < window["width"] < 450 and window["height"] > 100
                    )
                    monitor = next(
                        monitor
                        for monitor in native.call("monitors")
                        if monitor["bounds"]["x"]
                        <= tray["x"]
                        < monitor["bounds"]["x"] + monitor["bounds"]["width"]
                    )
                    bounds = monitor["bounds"]
                    center = tray["x"] + tray["width"] / 2
                    expected = max(
                        bounds["x"] + compact["width"] / 2,
                        min(
                            center, bounds["x"] + bounds["width"] - compact["width"] / 2
                        ),
                    )
                    assert abs(compact["x"] + compact["width"] / 2 - expected) <= 8, (
                        tray,
                        compact,
                        monitor,
                    )
                    assert (
                        tray["y"] <= compact["y"] <= tray["y"] + tray["height"] + 60
                    ), (tray, compact)
                    native.key("escape")
                    native.click_tray(application.pid, double_click=True)
                    native.wait(
                        "windows",
                        pid=application.pid,
                        predicate=lambda windows: any(
                            window["width"] > 500 for window in windows
                        ),
                    )
                    assert native.call("application-state", pid=application.pid)[
                        "regular"
                    ]
                    main = next(
                        window
                        for window in native.call("windows", pid=application.pid)
                        if window["width"] > 500
                    )
                    cover = native.call("fixture-window", visible=True)
                    try:
                        native.wait(
                            "application-state",
                            pid=application.pid,
                            predicate=lambda state: not state["active"],
                        )
                        native.wait(
                            "window-order",
                            predicate=lambda windows: window_precedes(
                                windows, cover["handle"], main["handle"]
                            ),
                        )
                        native.click_tray(application.pid)
                        native.wait(
                            "ax-rect",
                            pid=application.pid,
                            identifier="compact-open-window",
                        )
                        deadline = time.monotonic() + 2 * native.call(
                            "double-click-interval"
                        )
                        while time.monotonic() < deadline:
                            assert window_precedes(
                                native.call("window-order"),
                                cover["handle"],
                                main["handle"],
                            )
                            time.sleep(0.02)
                        native.click_tray(application.pid)
                        native.wait(
                            "ax-rect",
                            pid=application.pid,
                            identifier="compact-open-window",
                            predicate=lambda rect: rect is None,
                        )
                        # Observe a separate single-click dismissal before reopening;
                        # immediate timed pairs are covered by the double-click case.
                        deadline = time.monotonic() + 2 * native.call(
                            "double-click-interval"
                        )
                        while time.monotonic() < deadline:
                            assert window_precedes(
                                native.call("window-order"),
                                cover["handle"],
                                main["handle"],
                            )
                            time.sleep(0.02)
                        native.click_tray(application.pid)
                        native.wait(
                            "ax-rect",
                            pid=application.pid,
                            identifier="compact-open-window",
                        )
                        native.wait(
                            "application-state",
                            pid=application.pid,
                            predicate=lambda state: state["active"],
                        )
                        native.key("escape")
                        native.wait(
                            "ax-rect",
                            pid=application.pid,
                            identifier="compact-open-window",
                            predicate=lambda rect: rect is None,
                        )
                        native.wait(
                            "window-order",
                            predicate=lambda windows: window_precedes(
                                windows, cover["handle"], main["handle"]
                            ),
                        )
                    finally:
                        native.call("fixture-window", visible=False)
                    native.wait("focus", pid=application.pid)
                    native.key("quit")
                    native.wait(
                        "windows",
                        pid=application.pid,
                        predicate=lambda windows: not any(
                            window["width"] > 500 for window in windows
                        ),
                    )
                    assert native.call("application-state", pid=application.pid)[
                        "accessory"
                    ]
                    native.click_tray(application.pid)
                    native.wait(
                        "ax-rect", pid=application.pid, identifier="compact-quit"
                    )
                    if cycle == 0:
                        quit_button = native.wait(
                            "ax-rect",
                            pid=application.pid,
                            identifier="compact-quit",
                            role="AXButton",
                        )
                        native.call(
                            "click",
                            x=quit_button["x"] + quit_button["width"] / 2,
                            y=quit_button["y"] + quit_button["height"] / 2,
                        )
                    else:
                        native.key("escape")
                        native.click_tray(application.pid, right=True)
                        native.wait("menu-open", pid=application.pid)
                        native.key("end")
                        native.key("enter")
                    assert application.wait(timeout=20) == 0
                    application = None
                    log.close()
                    shutil.rmtree(installation)
                    assert fixtures.call(["daemon", "status"], database) == owner_status
                    assert queue_fingerprint(database) == before
                    evidence.append(
                        {
                            "cycle": cycle + 1,
                            "signature": True,
                            "adaptive_icon": True,
                            "left_click_popover": True,
                            "tray_rect": tray,
                            "compact_window": compact,
                            "cmd_q_hides_dock_preserves_owner": True,
                            "status_double_click_restores_main_and_dock": True,
                            "deliberate_close_preserves_menu_bar_only": True,
                            "compact_dismiss_preserves_background_main": True,
                            "explicit_quit": "compact"
                            if cycle == 0
                            else "context-menu",
                            "retained_owner": owner_path,
                            "queue_unchanged": True,
                        }
                    )
            finally:
                if application is not None:
                    application.terminate()
                    application.wait(timeout=20)
                fixtures.stop()
    finally:
        native.stop()
        (output / "report.json").write_text(json.dumps(evidence, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cli", type=Path, required=True)
    parser.add_argument("--app", type=Path, required=True)
    run(parser.parse_args())
