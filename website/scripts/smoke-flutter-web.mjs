import { chromium } from "playwright";

const baseUrl = process.env.SNOTEE_SMOKE_URL || "http://127.0.0.1:3000";
const browser = await chromium.launch({ headless: true });
const page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
const pageErrors = [];
const failedRequests = [];
const runtimeResponses = new Map();

page.on("pageerror", (error) => pageErrors.push(error.message));
page.on("requestfailed", (request) => {
  failedRequests.push(`${request.url()} — ${request.failure()?.errorText ?? "request failed"}`);
});
page.on("response", (response) => {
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
  await page.waitForSelector("flt-glass-pane", { timeout: 60000 });
  await page.waitForFunction(() => {
    const canvas = document.querySelector("flt-glass-pane canvas");
    if (!(canvas instanceof HTMLCanvasElement)) return false;
    const rect = canvas.getBoundingClientRect();
    return rect.width > 100 && rect.height > 100;
  }, { timeout: 60000 });

  // The home screen opens the local database during startup. Both SQLite
  // runtime assets must be fetched successfully, not merely present at build.
  await page.waitForFunction(() => {
    const entries = performance.getEntriesByType("resource").map((entry) => entry.name);
    return entries.some((url) => url.includes("sqflite_sw.js")) &&
      entries.some((url) => url.includes("sqlite3.wasm"));
  }, { timeout: 60000 });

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

  console.log("Snotee Web smoke test passed: /app redirects, Flutter paints, SQLite worker and WASM load.");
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
