// Exercise the built website in headed Chromium and capture displayed pixels.
const assert = require("node:assert/strict");
const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const { spawnSync } = require("node:child_process");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..");
const config = require("../tests/website/config.json");
const mode = process.argv[2] || "verify";
assert(["verify", "generate"].includes(mode));
assert.equal(process.env.GITHUB_ACTIONS, "true", "Use a disposable CI desktop");
const platform = { darwin: "macos", win32: "windows", linux: "linux" }[
  process.platform
];
const output = path.join(root, "website-test-results", platform);
fs.mkdirSync(output, { recursive: true });
const python =
  process.env.PYTHON || (process.platform === "win32" ? "python" : "python3");

function compare(...args) {
  const result = spawnSync(
    python,
    ["tooling/website_screenshots.py", ...args],
    {
      cwd: root,
      stdio: "inherit",
    },
  );
  assert.equal(result.status, 0, "Native website screenshot check failed");
}

const mime = {
  ".html": "text/html",
  ".js": "text/javascript",
  ".css": "text/css",
  ".svg": "image/svg+xml",
  ".ttf": "font/ttf",
};
const server = http.createServer((request, response) => {
  const name = new URL(request.url, "http://localhost").pathname;
  const file = path.resolve(
    root,
    "website/dist",
    name === "/" ? "index.html" : `.${name}`,
  );
  if (
    !file.startsWith(path.join(root, "website/dist") + path.sep) ||
    !fs.existsSync(file)
  ) {
    response.writeHead(404).end();
    return;
  }
  response.writeHead(200, {
    "Content-Type": mime[path.extname(file)] || "application/octet-stream",
  });
  fs.createReadStream(file).pipe(response);
});

async function brand(page, theme) {
  await page.waitForFunction((expected) => {
    const logo = document.querySelector("#brand-logo");
    return (
      document.documentElement.dataset.theme === expected &&
      logo.getAttribute("src") === `assets/anyq-${expected}.svg` &&
      logo.complete &&
      logo.naturalWidth > 0 &&
      logo.naturalWidth === logo.naturalHeight &&
      document.querySelector("#favicon").getAttribute("href") ===
        logo.getAttribute("src")
    );
  }, theme);
  const favicon = await page.evaluate(async () => {
    const response = await fetch(document.querySelector("#favicon").href);
    return { status: response.status, text: await response.text() };
  });
  assert.equal(favicon.status, 200);
  assert.equal(
    favicon.text,
    fs.readFileSync(
      path.join(root, `website/assets/anyq-${theme}.svg`),
      "utf8",
    ),
  );
}

async function run() {
  const display = spawnSync(
    python,
    ["tooling/website_screenshots.py", "scale", output],
    { cwd: root, encoding: "utf8" },
  );
  assert.equal(display.status, 0, display.stderr);
  const scale = Number(display.stdout.trim());
  assert([1, 2].includes(scale));
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const origin = `http://127.0.0.1:${server.address().port}`;
  for (const [view, viewport] of Object.entries(config.viewports)) {
    for (const language of ["en", "ru"]) {
      for (const theme of ["light", "dark"]) {
        const name = `${view}-${theme}-${language}`;
        for (let repeat = 0; repeat < 2; repeat++) {
          const browser = await chromium.launch({
            headless: false,
            args: ["--force-color-profile=srgb", "--window-position=10,30"],
          });
          try {
            const context = await browser.newContext({
              viewport,
              deviceScaleFactor: scale,
              locale: `${language}-${language === "ru" ? "RU" : "US"}`,
              timezoneId: "UTC",
              colorScheme: theme === "dark" ? "light" : "dark",
              reducedMotion: "reduce",
            });
            await context.route("**/*", (route) =>
              new URL(route.request().url()).origin === origin
                ? route.continue()
                : route.abort(),
            );
            const page = await context.newPage();
            const nativeWindow = await context.newCDPSession(page);
            const { windowId } = await nativeWindow.send(
              "Browser.getWindowForTarget",
            );
            await nativeWindow.send("Browser.setContentsSize", {
              windowId,
              width: viewport.width,
              height: viewport.height,
            });
            const errors = [];
            page.on("pageerror", (error) => errors.push(error.message));
            await page.clock.setFixedTime(new Date(config.clock));
            await page.goto(`${origin}/?theme=${theme}&lang=${language}`);
            await brand(page, theme);
            const logoBox = await page.locator("#brand-logo").boundingBox();
            const logoSize = viewport.width <= 520 ? 24 : 28;
            assert.deepEqual(
              [logoBox.width, logoBox.height],
              [logoSize, logoSize],
            );
            assert.equal(
              await page.locator("html").getAttribute("lang"),
              language,
            );
            const other = theme === "dark" ? "light" : "dark";
            await page.locator("#theme").click();
            await brand(page, other);
            await page.reload();
            await brand(page, other);
            await page.locator("#theme").click();
            await brand(page, theme);
            await page.emulateMedia({ colorScheme: theme });
            await brand(page, theme);
            await page.emulateMedia({ colorScheme: other });
            await brand(page, theme);
            await page.goto(`${origin}/?lang=${language}`);
            await page.evaluate(() => localStorage.removeItem("anyq-theme"));
            await page.reload();
            await brand(page, other);
            await page.emulateMedia({ colorScheme: theme });
            await brand(page, theme);
            await page.evaluate(async () => {
              await document.fonts.ready;
              document.activeElement?.blur();
              getSelection().removeAllRanges();
              scrollTo(0, 0);
              await new Promise((resolve) =>
                requestAnimationFrame(() => requestAnimationFrame(resolve)),
              );
            });
            await page.addStyleTag({
              content:
                "*,*::before,*::after{animation:none!important;transition:none!important;caret-color:transparent!important}",
            });
            await page.mouse.move(1, viewport.height - 1);
            const geometry = await page.evaluate(() => ({
              x: screenX,
              y: screenY,
              outerWidth,
              outerHeight,
              width: innerWidth,
              height: innerHeight,
              scale: devicePixelRatio,
            }));
            assert.deepEqual(
              [geometry.width, geometry.height],
              [viewport.width, viewport.height],
            );
            const inset = config.capture_inset;
            geometry.capture = {
              x: inset,
              y: inset,
              width: viewport.width - inset * 2,
              height: viewport.height - inset * 2,
            };
            for (const selector of ["#brand-logo", "#theme", "#language"]) {
              const box = await page.locator(selector).boundingBox();
              assert(
                box.x >= inset &&
                  box.y >= inset &&
                  box.x + box.width <= viewport.width - inset &&
                  box.y + box.height <= viewport.height - inset,
                `${selector} must remain completely inside the native capture`,
              );
            }
            const stem = path.join(output, `${name}.${repeat}`);
            fs.writeFileSync(`${stem}.json`, JSON.stringify(geometry));
            await page.screenshot({
              path: `${stem}.reference.png`,
              animations: "disabled",
              clip: geometry.capture,
            });
            compare("capture", stem);
            assert.deepEqual(errors, []);
            console.log(`Native website: ${name}, clean browser ${repeat + 1}`);
          } finally {
            await browser.close();
          }
        }
      }
    }
  }
  compare("compare", mode);
}

run()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(() => server.close());
