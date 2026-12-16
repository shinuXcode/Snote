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

  // Flutter's current web renderer exposes its UI through the DOM/semantics
  // tree; flt-glass-pane can legitimately remain hidden. Verify visible app
  // content instead of requiring a renderer-internal element to be visible.
  await page.getByText("Welcome to Snote", { exact: true }).waitFor({ timeout: 60000 });
  const skipGuide = page.getByText("Skip guide", { exact: true });
  if (await skipGuide.count()) await skipGuide.click();
  await page.waitForFunction(() => {
    const text = document.body?.innerText ?? "";
    return text.trim().length > 30 && !text.includes("Welcome to Snote");
  }, null, { timeout: 30000 });

  // The notebook opens SQLite after the first-run guide is dismissed. Check
  // the real worker and WASM requests, not just the presence of copied files.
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
