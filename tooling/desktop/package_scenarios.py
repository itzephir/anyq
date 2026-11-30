"""Install real shipping packages and preserve the owner across removal and reinstall."""

import hashlib
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

import document_observation
from fixtures import Fixtures, queue_fingerprint
from native_session import NativeSession
from renderer_lifetime import wait_for_renderers
from screenshots import platform_name


class Package:
    def __init__(self, bundles, home):
        self.home = Path(home).resolve()
        if sys.platform == "darwin":
            self.source = next(Path(bundles).glob("macos/*.app"))
            self.installed = self.home / "Applications" / self.source.name
            self.executable = self.installed / "Contents/MacOS/anyq-panel"
        elif sys.platform == "win32":
            assert os.environ.get("GITHUB_ACTIONS") == "true", (
                "Use a disposable Windows CI machine"
            )
            self.source = next(Path(bundles).glob("nsis/*-setup.exe"))
            self.installed = self.home / "Installed panel with spaces"
            self.executable = self.installed / "anyq-panel.exe"
        else:
            assert os.environ.get("GITHUB_ACTIONS") == "true", (
                "Use a disposable Linux CI machine"
            )
            self.source = next(Path(bundles).glob("deb/*.deb"))
            self.name = subprocess.check_output(
                ["dpkg-deb", "--field", str(self.source), "Package"], text=True
            ).strip()
            self.executable = Path("/usr/bin/anyq-panel")

    def install(self):
        if sys.platform == "darwin":
            self.installed.parent.mkdir(parents=True, exist_ok=True)
            subprocess.run(
                ["ditto", str(self.source), str(self.installed)], check=True, timeout=60
            )
            subprocess.run(
                ["codesign", "--verify", "--deep", "--strict", str(self.installed)],
                check=True,
                timeout=30,
            )
            info = plistlib.loads((self.installed / "Contents/Info.plist").read_bytes())
            catalog = self.installed / "Contents/Resources/Assets.car"
            assert info.get("CFBundleIconName") and catalog.is_file(), (
                "The macOS package must include its adaptive application icon"
            )
        elif sys.platform == "win32":
            subprocess.run(
                subprocess.list2cmdline([str(self.source)])
                + f" /S /D={self.installed}",
                executable=str(self.source),
                check=True,
                timeout=90,
            )
        else:
            subprocess.run(
                ["sudo", "dpkg", "--install", str(self.source)], check=True, timeout=60
            )
            files = subprocess.check_output(
                ["dpkg-query", "--listfiles", self.name], text=True
            )
            assert str(self.executable) in files.splitlines()
            assert any(path.endswith(".desktop") for path in files.splitlines())
        deadline = time.monotonic() + 30
        while not self.executable.is_file():
            assert time.monotonic() < deadline, (
                self.executable,
                list(self.executable.parent.glob("*")),
            )
            time.sleep(0.05)

    def remove(self):
        if sys.platform == "darwin":
            shutil.rmtree(self.installed)
        elif sys.platform == "win32":
            uninstallers = list(self.installed.glob("uninstall*.exe"))
            assert len(uninstallers) == 1, uninstallers
            subprocess.run([str(uninstallers[0]), "/S"], check=True, timeout=90)
        else:
            subprocess.run(
                ["sudo", "dpkg", "--remove", self.name], check=True, timeout=60
            )
        deadline = time.monotonic() + 30
        while self.executable.exists():
            assert time.monotonic() < deadline, (
                f"Installed executable survived removal: {self.executable}"
            )
            time.sleep(0.05)


def run(cli, bundles, home, output, configuration):
    home = Path(home)
    fixtures = Fixtures(cli, home, configuration)
    observation = configuration["package_observation"]
    assert len(observation["stages"]) == 3
    database = fixtures.create(observation["fixture"])
    fixtures.call(["daemon", "stop"], database)
    # This fixture makes the package's queue the current default. Its retained
    # GUI owner must be the first owner after installation.
    fixtures.environment["ANYQ_DB"] = str(database)
    plugin_directory = home / ".anyq/plugins"
    for name in ("shell", "timeout"):
        (
            plugin_directory / (name + (".exe" if sys.platform == "win32" else ""))
        ).unlink(missing_ok=True)
    preferences = home / ".anyq/panel.toml"
    preferences.write_text(
        f'database_override = {json.dumps(str(database))}\ntheme = "dark"\nlanguage = "en"\n',
        encoding="utf-8",
    )
    shared = home / ".anyq/config.toml"
    saved = {
        path: hashlib.sha256(path.read_bytes()).hexdigest()
        for path in [preferences, shared]
    }
    before = queue_fingerprint(database)
    package = Package(bundles, home)
    native = NativeSession(home, fixtures.environment)
    client = None
    owner = None
    report = []
    try:
        for cycle in range(2):
            package.install()
            log = (home / f"installed-panel-{cycle}.log").open("ab")
            try:
                client = subprocess.Popen(
                    [str(package.executable)],
                    env=fixtures.environment,
                    stdout=log,
                    stderr=log,
                )
                windows = native.wait(
                    "windows",
                    pid=client.pid,
                    predicate=lambda windows: any(
                        window["width"] >= 360 and window["height"] >= 500
                        for window in windows
                    ),
                )
                provisioned = [
                    plugin_directory
                    / (name + (".exe" if sys.platform == "win32" else ""))
                    for name in ("shell", "timeout")
                ]
                deadline = time.monotonic() + 20
                while not all(path.is_file() for path in provisioned):
                    assert client.poll() is None and time.monotonic() < deadline, (
                        "Package did not provision its plugin payload"
                    )
                    time.sleep(0.05)
                for path in provisioned:
                    assert path.stat().st_size > 0
                assert not (plugin_directory / ".catalog.toml").exists(), (
                    "Package implicitly changed plugin enablement"
                )
                if sys.platform == "win32":
                    assert not Path(str(package.executable) + ".WebView2").exists(), (
                        "Browser state must live outside the installation"
                    )
                deadline = time.monotonic() + 20
                while "running" not in (
                    current := fixtures.call(["daemon", "status"], database)
                ):
                    assert client.poll() is None and time.monotonic() < deadline, (
                        current
                    )
                    time.sleep(0.05)
                if owner is None:
                    owner = current
                assert current == owner

                def expected(stage):
                    state = observation["stages"][stage]
                    return state | {
                        "required": observation["required"] + state["required"]
                    }

                initial_document = document_observation.wait(
                    native, client.pid, expected(cycle)
                )
                assert queue_fingerprint(database) == before
                for command in observation["stages"][cycle + 1]["commands"]:
                    fixtures.call(command, database)
                before = queue_fingerprint(database)
                updated_document = document_observation.wait(
                    native, client.pid, expected(cycle + 1)
                )
                assert queue_fingerprint(database) == before
                retained = None
                if sys.platform in ("darwin", "win32"):
                    match = re.fullmatch(r"daemon is running \(pid (\d+)\)", owner)
                    assert match, owner
                    executable = Path(native.call("process-path", pid=int(match[1])))
                    digest = hashlib.sha256(package.executable.read_bytes()).hexdigest()
                    name = "anyq-owner.exe" if sys.platform == "win32" else "anyq-owner"
                    retained = home / ".anyq" / "owners" / digest / name
                    assert executable.samefile(retained), (executable, retained)
                    assert executable.name == name, executable
                    assert executable.parent.name == digest, executable
                    assert hashlib.sha256(executable.read_bytes()).hexdigest() == digest
                task_names = fixtures.call(["task", "--list"], database)
                if sys.platform in ("darwin", "win32"):
                    native.select_menu(client.pid, "Quit anyq")
                else:
                    native.close_window(client.pid)
                assert client.wait(timeout=20) == 0
                client = None
                wait_for_renderers(home)
                after_quit = fixtures.call(["daemon", "status"], database)
                assert after_quit == owner, ("after client quit", owner, after_quit)
            finally:
                log.close()
            package.remove()
            after_removal = fixtures.call(["daemon", "status"], database)
            assert after_removal == owner, (
                "after package removal",
                owner,
                after_removal,
            )
            assert fixtures.call(["task", "--list"], database) == task_names
            if retained:
                assert retained.is_file(), retained
                assert hashlib.sha256(retained.read_bytes()).hexdigest() == digest
            assert queue_fingerprint(database) == before
            assert {
                path: hashlib.sha256(path.read_bytes()).hexdigest() for path in saved
            } == saved
            report.append(
                {
                    "cycle": cycle + 1,
                    "installed_window": windows,
                    "owner": owner,
                    "retained_executable": str(retained) if retained else None,
                    "removal": "passed",
                    "queue_and_preferences": "unchanged",
                    "ui_observation": {
                        "initial_document": initial_document,
                        "after_cli_update": updated_document,
                    },
                }
            )
        destination = Path(output) / platform_name() / "package-integration.json"
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_text(
            json.dumps(
                {"result": "passed", "package": package.source.name, "cycles": report},
                indent=2,
            )
            + "\n",
            encoding="utf-8",
        )
    finally:
        destination = Path(output) / platform_name()
        destination.mkdir(parents=True, exist_ok=True)
        try:
            if client and client.poll() is None:
                client.terminate()
                client.wait(timeout=10)
            fixtures.stop()
            if package.executable.exists():
                package.remove()
            native.stop()
        finally:
            for log in home.glob("*.log"):
                shutil.copyfile(log, destination / log.name)
