"""Drive real native webviews through the private test-only transport."""

import json
import math
import subprocess
import sys
import time
from pathlib import Path

from fixtures import environment
from renderer_lifetime import wait_for_renderers


class Driver:
    def __init__(self, executable, home, database, clock_ms, browser_arguments=None):
        self.executable = Path(executable).resolve()
        self.home = Path(home)
        self.database = Path(database)
        self.directory = self.home / "driver"
        self.directory.mkdir(parents=True, exist_ok=True)
        self.environment = environment(self.home, self.database) | {
            "ANYQ_PANEL_TEST_DIR": str(self.directory),
            "ANYQ_PANEL_TEST_CLOCK": str(clock_ms),
        }
        self.environment.pop("WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS", None)
        if sys.platform == "win32" and browser_arguments is not None:
            self.environment["WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS"] = (
                browser_arguments
            )
        self.process = None
        self.sequence = 0
        self.log = None

    def start(self, status="live", viewport=(1000, 620), decorations=None):
        self.sequence = 0
        for message in self.directory.glob("*.json"):
            message.unlink()
        self.log = (self.home / "panel.log").open("ab")
        self.process = subprocess.Popen(
            [str(self.executable)],
            env=self.environment,
            stdout=self.log,
            stderr=self.log,
        )
        self.wait("return Boolean(window.__TAURI__?.core);")
        self.resize(*viewport, decorations=decorations)
        self.wait(
            f"return (await window.__TAURI__.core.invoke('get_panel_state')).status === {json.dumps(status)};"
        )
        self.wait(f"return Boolean(document.querySelector('.status.{status}'));")

    def call(self, script="return null;", window="main", **native):
        self.sequence += 1
        command = {"id": self.sequence, "window": window, "script": script} | native
        temporary = self.directory / f"command-{self.sequence}.tmp"
        temporary.write_text(json.dumps(command), encoding="utf-8")
        temporary.replace(self.directory / f"command-{self.sequence}.json")
        response = self.directory / f"response-{self.sequence}.json"
        deadline = time.monotonic() + 25
        while True:
            try:
                result = json.loads(response.read_text(encoding="utf-8"))
                break
            except FileNotFoundError:
                pass
            except PermissionError:
                if sys.platform != "win32":
                    raise
            if self.process.poll() is not None:
                raise AssertionError(
                    f"Panel exited: {(self.home / 'panel.log').read_text(errors='replace')}"
                )
            if time.monotonic() >= deadline:
                raise AssertionError(f"Native UI command timed out: {command}")
            time.sleep(0.02)
        if not result["payload"]["ok"]:
            raise AssertionError(result["payload"])
        return result

    def wait(self, script, window="main", timeout=20):
        deadline = time.monotonic() + timeout
        while True:
            result = self.call(script, window)
            if result["payload"].get("value"):
                return result
            if time.monotonic() >= deadline:
                diagnostic = self.call(
                    "return {url:location.href,text:document.body.innerText,html:document.documentElement.outerHTML.slice(0,4000)};",
                    window,
                )
                raise AssertionError(
                    f"Native UI condition timed out: {script}; document: {diagnostic}"
                )
            time.sleep(0.05)

    def resize(self, width, height, window="main", decorations=None, resize_gate=None):
        requested_width, requested_height = width, height
        deadline = time.monotonic() + 20
        result = None
        frame = None
        while time.monotonic() < deadline:
            response = self.call(
                window=window,
                native="resize",
                width=requested_width,
                height=requested_height,
                **({"decorations": decorations} if decorations is not None else {}),
                **({"resize_gate": resize_gate} if resize_gate else {}),
            )
            previous = None
            while time.monotonic() < deadline:
                frame = response["rect"]
                expected = [
                    math.floor(requested_width * frame["scale"] + 0.5),
                    math.floor(requested_height * frame["scale"] + 0.5),
                ]
                result = response["payload"]["viewport"]
                applied = [frame["width"], frame["height"]] == expected
                if applied and result == [width, height]:
                    return
                if applied and result == previous and all(result):
                    break
                previous = result if applied else None
                response = self.call(window=window)
            else:
                break

            requested_width += width - result[0]
            requested_height += height - result[1]
        raise AssertionError(
            f"Native viewport did not reach {[width, height]}: "
            f"viewport={result}, native={frame}, requested="
            f"{[requested_width, requested_height]}"
        )

    def state(self):
        return self.call(
            "return await window.__TAURI__.core.invoke('get_panel_state');"
        )["payload"]["value"]

    def shell_state(self):
        return self.call(native="shell-state")["payload"]["value"]

    def wait_shell(self, condition, timeout=20):
        deadline = time.monotonic() + timeout
        while True:
            state = self.shell_state()
            if condition(state):
                return state
            assert time.monotonic() < deadline, state
            time.sleep(0.05)

    def click(self, selector, window="main"):
        return self.call(
            f"document.querySelector({json.dumps(selector)}).click();", window
        )

    def fill(self, selector, value):
        return self.call(
            f"const element=document.querySelector({json.dumps(selector)});"
            f"element.value={json.dumps(value)};element.dispatchEvent(new Event('input',{{bubbles:true}}));"
        )

    def select(self, selector, value):
        return self.call(
            f"const element=document.querySelector({json.dumps(selector)});"
            f"element.value={json.dumps(value)};element.dispatchEvent(new Event('change',{{bubbles:true}}));"
        )

    def stop(self):
        if self.process and self.process.poll() is None:
            self.call(native="quit")
            self.process.wait(timeout=10)
        wait_for_renderers(self.home)
        if self.log:
            self.log.close()
