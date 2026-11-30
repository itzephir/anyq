"""Keep real panel geometry stable across content and topic overflow changes."""


def run(driver, configuration):
    fixture = configuration["scrollbar_layout"]

    def measure():
        return driver.call(
            "const content=innerWidth<=530?document.scrollingElement:document.querySelector('.content');"
            "return {overflow:content.scrollHeight>content.clientHeight,"
            "rects:[...document.querySelectorAll('.content-header,.header-actions,.overview,.stat,.queue-header input,.task-table')].map(el=>{"
            "const r=el.getBoundingClientRect();return [r.x,r.width];})};"
        )["payload"]["value"]

    for viewport in fixture["viewports"]:
        driver.resize(*viewport)
        driver.call(
            f"[...document.querySelectorAll('[data-topic]')].find(el=>el.querySelector('.topic-name').textContent==={fixture['topic']!r}).click();"
        )
        if viewport[0] <= 530:
            driver.fill("#task-search", fixture["narrow_task_filter"])
        before = measure()
        assert not before["overflow"], (
            "fixture must fit before details",
            viewport,
            before,
        )

        driver.click(f'[data-task="{fixture["task"]}"]')
        driver.wait("return Boolean(document.querySelector('.detail-grid'));")
        after = measure()

        assert after["overflow"], ("details must introduce overflow", viewport, after)
        assert before["rects"] == after["rects"], (viewport, before, after)

        if viewport[0] <= 530:
            driver.fill("#topic-search", fixture["topic"])
            short = driver.call(
                "const list=document.querySelector('.topic-list');"
                "return {overflow:list.scrollWidth>list.clientWidth,height:list.getBoundingClientRect().height,"
                "contentTop:document.querySelector('.content').getBoundingClientRect().top};"
            )["payload"]["value"]

            driver.fill("#topic-search", "")
            long = driver.call(
                "const list=document.querySelector('.topic-list');"
                "return {overflow:list.scrollWidth>list.clientWidth,height:list.getBoundingClientRect().height,"
                "contentTop:document.querySelector('.content').getBoundingClientRect().top};"
            )["payload"]["value"]

            assert not short["overflow"] and long["overflow"], (short, long)
            assert (short["height"], short["contentTop"]) == (
                long["height"],
                long["contentTop"],
            ), (short, long)

    driver.resize(*configuration["visual_defaults"]["viewport"])
    driver.call(
        f"[...document.querySelectorAll('[data-topic]')].find(el=>el.querySelector('.topic-name').textContent==={fixture['topic']!r}).click();"
    )
    driver.fill("#topic-search", fixture["topic"])
    before = driver.call(
        "const list=document.querySelector('.topic-list');const r=list.querySelector('[data-topic]').getBoundingClientRect();"
        "return {overflow:list.scrollHeight>list.clientHeight,x:r.x,width:r.width};"
    )["payload"]["value"]
    assert not before["overflow"], before

    driver.fill("#topic-search", "")
    after = driver.call(
        f"const list=document.querySelector('.topic-list');const el=[...list.querySelectorAll('[data-topic]')].find(el=>el.querySelector('.topic-name').textContent==={fixture['topic']!r});"
        "const r=el.getBoundingClientRect();return {overflow:list.scrollHeight>list.clientHeight,x:r.x,width:r.width};"
    )["payload"]["value"]

    assert after["overflow"], after
    assert (before["x"], before["width"]) == (after["x"], after["width"]), (
        before,
        after,
    )
