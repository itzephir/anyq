"""Native application scenarios backed by real CLI/daemon/SQLite processes."""

import json
import os
import sqlite3
import time
from contextlib import closing
from pathlib import Path

import scrollbar_scenarios
from driver import Driver
from fixtures import (
    Fixtures,
    directory_alias,
    same_source_path,
    unavailable_observation,
)
from fixtures import (
    queue_fingerprint as fingerprint,
)
from resize_scenarios import verify as verify_deferred_resize
from screenshots import platform_name


def run(cli, panel, home, output, configuration):
    home = Path(home)
    fixtures = Fixtures(cli, home, configuration)
    database = fixtures.create("primary")
    alternate = fixtures.create("alternate")
    empty = fixtures.create("empty")
    missing = fixtures.create("missing")
    incompatible = fixtures.create("incompatible")
    uninitialized = fixtures.create("uninitialized")
    scrolling = fixtures.create("scrolling")
    alias_primary = fixtures.create("alias_primary")
    alias_alternate = fixtures.create("alias_alternate")

    def call(*arguments, db=database):
        return fixtures.call(list(arguments), db)

    hostile = configuration["fixtures"]["primary"]["commands"][5][2][1:-1]
    (home / ".anyq/panel.toml").write_text(
        'theme = "dark"\nlanguage = "en"\n', encoding="utf-8"
    )
    original = fingerprint(database)
    driver = Driver(panel, home, database, configuration["clock_ms"])
    platform = platform_name()
    (Path(output) / platform).mkdir(parents=True, exist_ok=True)

    def ui(script):
        return driver.call(script)["payload"].get("value")

    def settings():
        driver.click("#settings")
        driver.wait("return Boolean(document.querySelector('#save'));")

    def save():
        driver.click("#save")
        driver.wait("return !document.querySelector('#save');")

    def source(path, status="live", language=None, theme=None):
        settings()
        automatic = ui("return document.querySelector('#automatic').checked;")
        if (path is None) != automatic:
            driver.click("#automatic")
        if path is not None:
            driver.fill("#database-path", str(path))
        if language:
            driver.select("#language", language)
        if theme:
            driver.select("#theme", theme)
        save()
        driver.wait(
            f"return (await window.__TAURI__.core.invoke('get_panel_state')).status === {json.dumps(status)};"
        )

    try:
        driver.start(viewport=configuration["visual_defaults"]["viewport"])
        verify_deferred_resize(driver, Path(output) / platform / "resize-gated.json")
        state = driver.state()
        original_frame = state
        assert state["source"] == "environment"
        assert state["snapshot"]["running"] == 2
        assert state["snapshot"]["queued"] == 3
        assert len(state["snapshot"]["topics"]) == 6
        assert ui(
            f"return document.body.innerText.includes({json.dumps(hostile)}) && !window.injected;"
        )
        assert ui(
            "return document.querySelector('.topic-name').textContent.includes('<img');"
        )
        # Select a topic by canonical text instead of depending on sorted indexes.
        ui(
            "[...document.querySelectorAll('[data-topic]')].find(el=>el.querySelector('.topic-name').textContent==='cpu').click();"
        )
        scrollbar_scenarios.run(driver, configuration)
        driver.click('[data-task="1"]')
        driver.wait(
            "return JSON.stringify([...document.querySelectorAll('.resource-tags > span')].map(el=>el.textContent)) === '[\"cpu\",\"repo\"]';"
        )
        driver.fill("#task-search", "release")
        assert ui("return document.querySelectorAll('[data-task]').length;") == 1
        driver.fill("#task-search", "")
        assert ui("return document.querySelectorAll('[data-task]').length;") == 3
        driver.call(window="compact", native="compact")
        driver.wait(
            "return document.querySelector('.compact-counts')?.innerText.includes('running');",
            "compact",
        )
        compact = driver.call(
            "return await window.__TAURI__.core.invoke('get_panel_state');", "compact"
        )["payload"]["value"]
        assert compact["snapshot"] == driver.state()["snapshot"], (
            "Both surfaces must consume one accepted snapshot"
        )
        assert driver.call(
            "return [...document.querySelectorAll('.compact-counts strong')].map(el=>Number(el.textContent));",
            "compact",
        )["payload"]["value"] == [2, 3]
        driver.click("#open-main", "compact")
        driver.call(window="compact", native="compact")
        assert (
            driver.call(
                "return document.querySelectorAll('[data-open-topic]').length;",
                "compact",
            )["payload"]["value"]
            == 4
        )
        settings()
        driver.select("#theme", "light")
        driver.call(
            "[...document.querySelectorAll('[data-open-topic]')].find(button=>button.querySelector('.mono').textContent==='emulator').click();",
            "compact",
        )
        driver.wait(
            "return !document.querySelector('#save') && document.querySelector('.content-header h1')?.textContent==='emulator';"
        )
        assert driver.state()["preferences"]["theme"] == "dark"
        assert ui("return document.documentElement.dataset.theme;") == "dark"
        for window in ("main", "compact"):
            driver.wait(
                "const logo=document.querySelector('img.brand-mark');"
                "return Boolean(logo?.complete && logo.naturalWidth>0"
                " && logo.getAttribute('src')==='assets/anyq-dark.svg');",
                window,
            )
        assert ui("return document.querySelectorAll('[data-task]').length;") == 2
        ui(
            "[...document.querySelectorAll('[data-topic]')].find(button=>button.querySelector('.topic-name').textContent==='repo').click();"
        )
        driver.wait(
            "return document.querySelector('.content-header h1')?.textContent==='repo';"
        )
        assert ui("return document.querySelectorAll('[data-task]').length;") == 2
        source(None, language="ru", theme="light")
        driver.wait(
            "return document.documentElement.lang==='ru' && document.documentElement.dataset.theme==='light';"
        )
        for window in ("main", "compact"):
            driver.wait(
                "const logo=document.querySelector('img.brand-mark');"
                "return Boolean(logo?.complete && logo.naturalWidth>0"
                " && logo.getAttribute('src')==='assets/anyq-light.svg');",
                window,
            )
        settings()
        driver.click("#cancel")
        source(scrolling)
        driver.wait("return document.querySelectorAll('[data-topic]').length===16;")
        vertical = ui(
            "const list=document.querySelector('.topic-list');list.scrollTop=200;return list.scrollTop;"
        )
        assert vertical == 200
        call("topic", "create", "topic-new", db=scrolling)
        driver.wait(
            "return [...document.querySelectorAll('.topic-name')].some(element=>element.textContent==='topic-new');"
        )
        assert ui("return document.querySelector('.topic-list').scrollTop;") == vertical
        driver.resize(360, 650)
        horizontal = ui(
            "const list=document.querySelector('.topic-list');list.scrollLeft=300;return list.scrollLeft;"
        )
        assert horizontal == 300
        call("topic", "create", "topic-newer", db=scrolling)
        driver.wait(
            "return [...document.querySelectorAll('.topic-name')].some(element=>element.textContent==='topic-newer');"
        )
        assert (
            ui("return document.querySelector('.topic-list').scrollLeft;") == horizontal
        )
        driver.resize(*configuration["visual_defaults"]["viewport"])
        source(empty)
        assert driver.state()["snapshot"]["topics"] == []
        source(missing, "error")
        assert driver.state()["snapshot"] is None
        assert driver.state()["error_kind"] == "missing"
        assert not missing.exists()
        source(incompatible, "error")
        assert driver.state()["error_kind"] == "incompatible"
        assert incompatible.read_bytes() == b"not an anyq SQLite database\n"
        source(uninitialized, "error")
        assert driver.state()["error_kind"] == "incompatible"
        assert uninitialized.read_bytes() == b""
        source(None, language="en", theme="dark")
        assert fingerprint(database) == original, (
            "Read-only UI actions changed queue state"
        )
        alias = home / configuration["source_alias"]["directory"]
        directory_alias(alias, alias_primary.parent)
        source(alias / alias_primary.name)
        before_alias = driver.state()
        assert same_source_path(before_alias["path"], alias_primary), (
            before_alias["path"],
            str(alias_primary),
        )
        driver.click('[data-task="1"]')
        driver.wait("return Boolean(document.querySelector('.detail'));")
        directory_alias(alias, alias_alternate.parent)
        driver.click("#refresh")
        driver.wait(
            f"const state=await window.__TAURI__.core.invoke('get_panel_state');return state.status==='live' && state.generation>{before_alias['generation']};"
        )
        after_alias = driver.state()
        assert same_source_path(after_alias["path"], alias_alternate), (
            after_alias["path"],
            str(alias_alternate),
        )
        assert (
            after_alias["snapshot"]["tasks"][0]["name"]
            == configuration["source_alias"]["replacement_task"]
        )
        driver.wait("return !document.querySelector('.detail');")
        compact_alias = driver.call(
            "return await window.__TAURI__.core.invoke('get_panel_state');", "compact"
        )["payload"]["value"]
        assert compact_alias["generation"] == after_alias["generation"]
        assert compact_alias["snapshot"] == after_alias["snapshot"]
        assert "running" in call("daemon", "status", db=alias_primary)
        source(None)
        with unavailable_observation(database):
            driver.wait(
                "return (await window.__TAURI__.core.invoke('get_panel_state')).status==='stale';"
            )
            assert driver.state()["snapshot"]["running"] == 2
        driver.wait(
            "return (await window.__TAURI__.core.invoke('get_panel_state')).status==='live';"
        )
        owner = call("daemon", "status")
        call("daemon", "stop")
        driver.click("#refresh")
        deadline = time.monotonic() + 15
        while (
            restarted := call("daemon", "status")
        ) == owner or "stopped" in restarted:
            assert time.monotonic() < deadline, (
                "Panel did not restart its bundled owner"
            )
            time.sleep(0.05)
        driver.wait(
            "return (await window.__TAURI__.core.invoke('get_panel_state')).status==='live';"
        )
        driver.resize(360, 650)
        driver.resize(*configuration["visual_defaults"]["viewport"])
        ui(
            "[...document.querySelectorAll('[data-topic]')].find(el=>el.querySelector('.topic-name').textContent==='cpu').click();"
        )
        driver.click('[data-task="1"]')
        call("task", "complete", "build-ui")
        driver.wait(
            "return !(await window.__TAURI__.core.invoke('get_panel_state')).snapshot.tasks.some(task=>task.sequence===1);"
        )
        driver.wait(
            "return !document.querySelector('[data-task=\"1\"]') && !document.querySelector('.detail');"
        )
        after_completion = fingerprint(database)
        with closing(sqlite3.connect(database)) as connection, connection:
            connection.executemany(
                "INSERT INTO topics(name,capacity) VALUES (?,1)",
                [(f"limit-{index}",) for index in range(10_001)],
            )
        try:
            driver.click("#refresh")
            driver.wait(
                "return (await window.__TAURI__.core.invoke('get_panel_state')).error_kind==='limit' && (await window.__TAURI__.core.invoke('get_panel_state')).status==='stale';"
            )
            assert len(driver.state()["snapshot"]["topics"]) == 6
        finally:
            with closing(sqlite3.connect(database)) as connection, connection:
                connection.execute("DELETE FROM topics WHERE name LIKE 'limit-%'")
        driver.wait(
            "return (await window.__TAURI__.core.invoke('get_panel_state')).status==='live';"
        )
        assert fingerprint(database) == after_completion
        source(alternate)
        custom_owner = call("daemon", "status", db=alternate)
        call("daemon", "stop", db=alternate)
        driver.click("#refresh")
        driver.wait(
            "return (await window.__TAURI__.core.invoke('get_panel_state')).status==='stale';"
        )
        assert call("daemon", "status", db=alternate) == "daemon is stopped"
        call("daemon", "start", db=alternate)
        assert call("daemon", "status", db=alternate) != custom_owner
        driver.click("#refresh")
        driver.wait(
            "return (await window.__TAURI__.core.invoke('get_panel_state')).status==='live';"
        )
        assert driver.state()["snapshot"]["running"] == 0
        assert driver.state()["snapshot"]["queued"] == 1
        source_path = driver.state()["path"]
        driver.call(native="publish-state", payload=original_frame)
        assert (
            ui("return document.querySelector('.source-path').textContent;")
            == source_path
        )
        assert (
            ui(
                "return document.querySelector('.stat strong').textContent.replace(/\\s/g,'');"
            )
            == "0/2"
        )

        alternate_before = fingerprint(alternate)
        driver.stop()
        assert "running" in call("daemon", "status", db=alternate)
        driver.start(viewport=configuration["visual_defaults"]["viewport"])
        assert driver.state()["path"] == source_path
        assert driver.state()["source"] == "override"
        assert fingerprint(alternate) == alternate_before
        source(None)
        assert "database_override" not in (home / ".anyq/panel.toml").read_text()
        assert driver.state()["source"] == "environment"
        assert fingerprint(database) == after_completion
        tray = driver.call()["tray"]
        driver.call(native="close-main")
        if tray:
            assert driver.process.poll() is None
            driver.call(native="open-main")
            driver.stop()
        else:
            assert os.name != "nt" and os.uname().sysname == "Linux", (
                "A native tray should be available"
            )
            driver.process.wait(timeout=10)
        assert "running" in call("daemon", "status")
        assert fingerprint(database) == after_completion
        (Path(output) / platform / "integration.json").write_text(
            json.dumps(
                {
                    "result": "passed",
                    "native_tray": tray,
                    "scenarios": [
                        "current-snapshot",
                        "text-safety",
                        "details",
                        "search",
                        "shared-surfaces",
                        "compact-topic-leaves-settings-without-saving-draft",
                        "topic-scroll-preserved-on-live-updates",
                        "localization",
                        "themes",
                        "missing-no-create",
                        "incompatible-no-rewrite",
                        "uninitialized-no-create-or-rewrite",
                        "stale-recovery",
                        "owner-restart",
                        "narrow-layout",
                        "concurrent-completion",
                        "oversized-response",
                        "source-switch",
                        "canonical-alias-retarget-invalidates-selection",
                        "late-native-frame-rejected",
                        "preference-restart-reset",
                        "close-reopen-quit",
                        "ownership-preserved",
                    ],
                },
                indent=2,
            )
            + "\n"
        )
    finally:
        if driver.process and driver.process.poll() is None:
            driver.process.terminate()
            driver.process.wait(timeout=10)
        if driver.log:
            driver.log.close()
        Path(output).mkdir(parents=True, exist_ok=True)
        (Path(output) / "panel.log").write_bytes(
            (home / "panel.log").read_bytes() if (home / "panel.log").exists() else b""
        )
        fixtures.stop()
