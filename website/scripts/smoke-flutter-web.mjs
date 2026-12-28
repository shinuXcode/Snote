import { chromium } from "playwright";

const baseUrl = process.env.SNOTEE_SMOKE_URL || "http://127.0.0.1:3000";
const browser = await chromium.launch({ headless: true });
const context = await browser.newContext({ viewport: { width: 1440, height: 1000 } });
const page = await context.newPage();
const pageErrors = [];
const failedRequests = [];
const runtimeResponses = new Map();

page.on("pageerror", (error) => pageErrors.push(error.message));
context.on("requestfailed", (request) => {
  failedRequests.push(`${request.url()} — ${request.failure()?.errorText ?? "request failed"}`);
});
context.on("response", (response) => {
  const url = response.url();
  if (url.includes("sqflite_sw.js") || url.includes("sqlite3.wasm")) {
    runtimeResponses.set(url, response.status());
  }
});

try {
  const response = await page.goto(`${baseUrl}/app`, { waitUntil: "domcontentloaded" });
  if (!response || response.status() >= 400) {
    throw new Error(`/app returned HTTP ${response?.status() ?? "no response"}`);
  }

  await page.waitForURL((url) => url.pathname === "/snotee-web/index.html", { timeout: 15000 });

  // The Flutter renderer can keep flt-glass-pane hidden while a canvas
  // is already visible. Wait for the rendered canvas, not an internal wrapper.
  await page.waitForFunction(
    () => Array.from(document.querySelectorAll("canvas")).some((canvas) => {
      const rect = canvas.getBoundingClientRect();
      const style = window.getComputedStyle(canvas);
      return canvas.width > 0 &&
        canvas.height > 0 &&
        rect.width > 100 &&
        rect.height > 100 &&
        style.visibility !== "hidden" &&
        style.display !== "none" &&
        Number(style.opacity) > 0;
    }),
    null,
    { timeout: 60000 },
  );

  // The welcome guide is painted in Flutter's canvas; Skip guide is at the
  // right edge of the fixed 1440px smoke-test viewport.
  const viewport = page.viewportSize();
  await page.mouse.click(viewport.width - 54, 28);

  // Dismissing onboarding opens the local notebook database. Its worker and
  // WASM requests prove the app has progressed beyond the welcome guide.
  const deadline = Date.now() + 60000;
  while (runtimeResponses.size < 2 && Date.now() < deadline) {
    await new Promise((resolve) => setTimeout(resolve, 250));
  }

  const workerLoaded = [...runtimeResponses.keys()].some((url) => url.includes("sqflite_sw.js"));
  const wasmLoaded = [...runtimeResponses.keys()].some((url) => url.includes("sqlite3.wasm"));
  if (!workerLoaded || !wasmLoaded) {
    throw new Error(`SQLite worker/WASM did not both load: ${JSON.stringify([...runtimeResponses.entries()])}`);
  }

  const badRuntimeResponses = [...runtimeResponses.entries()].filter(([, status]) => status < 200 || status >= 300);
  if (badRuntimeResponses.length) {
    throw new Error(`SQLite runtime asset request failed: ${JSON.stringify(badRuntimeResponses)}`);
  }
  if (pageErrors.length) {
    throw new Error(`Browser JavaScript errors: ${pageErrors.join(" | ")}`);
  }
  if (failedRequests.length) {
    throw new Error(`Browser requests failed: ${failedRequests.join(" | ")}`);
  }

  console.log("Snotee Web smoke test passed: /app redirects, first-run guide can be dismissed, notebook renders, SQLite worker and WASM load.");
} catch (error) {
  await page.screenshot({ path: "/tmp/snotee-web-smoke-failure.png", fullPage: true }).catch(() => {});
  console.error(error);
  console.error("Final URL:", page.url());
  console.error("Runtime asset responses:", [...runtimeResponses.entries()]);
  console.error("Page errors:", pageErrors);
  console.error("Failed requests:", failedRequests);
  process.exitCode = 1;
} finally {
  await browser.close();
}
