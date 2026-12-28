// Opens the web build at several sizes, answers, adds and checks things. It
// pretends to be March 2026, to match the sample month in device_demo.dart.
// Fails on any error in the page.
import { chromium } from "playwright-core";
import { createServer } from "node:http";
import { readFile, mkdir } from "node:fs/promises";
import { extname, join } from "node:path";

const types = { ".html": "text/html", ".js": "text/javascript", ".json": "application/json", ".wasm": "application/wasm", ".png": "image/png", ".svg": "image/svg+xml", ".ttf": "font/ttf", ".otf": "font/otf" };
createServer(async (q, r) => {
  const path = decodeURIComponent(new URL(q.url, "http://x").pathname);
  try { const f = await readFile(join("webapp/dist", path === "/" ? "index.html" : path)); r.setHeader("content-type", types[extname(path) || ".html"] ?? "application/octet-stream"); r.end(f); }
  catch { r.statusCode = 404; r.end(); }
}).listen(8124);

await mkdir("web-check", { recursive: true });
const browser = await chromium.launch({ channel: "chrome" }), problems = [];
async function open(name, { day = 7, query = "", ...options }) {
  const context = await browser.newContext({ locale: "en-IN", ...options }), page = await context.newPage();
  await page.addInitScript((to) => { const real = Date.now, off = to - real(); Date.now = () => real() + off; }, Date.UTC(2026, 2, day, 5));
  page.on("pageerror", (e) => problems.push(`${name}: ${e.message}`));
  page.on("console", (m) => { if (m.type() === "error") problems.push(`${name}: ${m.text()}`); });
  const outside = new Set(); page.on("request", (q) => { const h = new URL(q.url()).host; if (h && h !== "localhost:8124") outside.add(h); });
  const start = Date.now(); await page.goto(`http://localhost:8124/${query}`); await page.waitForSelector("#wait", { state: "detached", timeout: 60000 }); await page.waitForTimeout(2500);
  console.log(name, "opened in", Date.now() - start, "ms; other addresses used:", [...outside].join(" ") || "none");
  return { page, shot: (n) => page.screenshot({ path: `web-check/${name}-${n}.png` }) };
}
const tap = async (page, role, text) => { await page.getByRole(role, { name: text }).first().click({ timeout: 15000 }); await page.waitForTimeout(1200); };

const phone = { viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true };
for (const [name, options] of Object.entries({
  desktop: { viewport: { width: 1440, height: 900 } },
  laptop: { viewport: { width: 1180, height: 760 }, colorScheme: "dark", day: 8 },
  small: { viewport: { width: 960, height: 680 }, day: 8 },
  phone,
  dark: { ...phone, colorScheme: "dark", day: 8 },
  new: { ...phone, query: "?empty" },
  newdesktop: { viewport: { width: 1440, height: 900 }, query: "?empty" },
})) {
  const { page, shot } = await open(name, options);
  const type = async (label, text) => { await page.getByLabel(label).last().click(); await page.waitForTimeout(500); await page.keyboard.type(text, { delay: 40 }); await page.waitForTimeout(700); };
  // The mouse on the tab itself, whatever the page's structure is.
  const go = async (label) => {
    const tab = page.locator("flt-semantics").filter({ hasText: new RegExp(`^${label}$`) }).last(), box = await tab.boundingBox();
    await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2); await page.waitForTimeout(1200);
  };
  try {
    await shot("1-month");
    if (options.query) {
      await tap(page, "button", "Rent"); await tap(page, "button", "Gym"); await shot("2-picked");
      await tap(page, "button", "Add 2 payments"); await type(/What does it cost/, "18000"); await shot("3-price");
      await tap(page, "button", "Next: Gym"); await type(/What does it cost/, "1499"); await tap(page, "button", "Save"); await shot("4-added");
      await go("Cards"); await shot("5-no-cards");
    } else if (options.isMobile) {
      if (options.day) { await tap(page, "button", "Start"); await page.keyboard.type("4216", { delay: 60 }); await shot("2-check"); await tap(page, "button", "Next"); await page.waitForTimeout(600); await shot("3-over"); }
      else {
        await tap(page, "button", "Cancel"); await shot("2-cancel"); await tap(page, "button", "Remind me tomorrow"); await shot("3-asked");
        await tap(page, "button", /^Broadband/); await shot("4-one"); await tap(page, "button", "Edit"); await shot("5-price"); await tap(page, "button", "Back"); await tap(page, "button", "Back");
        await go("Cards"); await shot("6-cards"); await tap(page, "button", /^Blue card/); await shot("7-card"); await tap(page, "button", "Back");
        await tap(page, "button", "Settings"); await shot("8-settings"); await tap(page, "button", "Back"); await go("Month");
        await tap(page, "button", "Add a payment"); await shot("9-pick");
      }
    } else {
      if (options.day) { await tap(page, "button", "Start"); await page.keyboard.type("4216", { delay: 60 }); await shot("2-check"); await tap(page, "button", "Back"); }
      await go("Cards"); await shot("3-cards");
      await tap(page, "button", "Edit"); await shot("4-card-edit"); await tap(page, "button", "Back");
      await go("Month"); await tap(page, "button", "Keep"); await page.waitForTimeout(600); await shot("5-kept");
      await tap(page, "button", /^Car loan/); await shot("6-one"); await tap(page, "button", "Back");
      await tap(page, "button", "Add a payment");
      await page.getByLabel("Search or type a name").first().click(); await page.waitForTimeout(500); await page.keyboard.type("Netflix", { delay: 30 }); await page.waitForTimeout(500);
      await page.getByRole("checkbox", { name: "Netflix" }).or(page.getByRole("button", { name: "Netflix" })).first().click(); await page.waitForTimeout(700); await tap(page, "button", "Clear search"); await shot("7-add");
      if (options.viewport.width < 1100) await tap(page, "button", "Continue with 1");
      await page.getByRole("button", { name: /^Next payment$/ }).first().click({ timeout: 15000 }); await page.waitForTimeout(700); await tap(page, "button", "OK");
      await tap(page, "button", "Add 1 to TickPocket"); await page.waitForTimeout(800); await shot("8-saved");
      await go("Everything"); await shot("9-everything");
      await go("Settings"); await shot("10-settings");
    }
    await page.reload(); await page.waitForSelector("#wait", { state: "detached", timeout: 60000 }); await page.waitForTimeout(2500); await shot("99-reloaded");
  } catch (e) { problems.push(`${name}: ${e.message.split("\n").slice(0, 3).join(" ")}`); await shot("failed"); }
  await page.close();
}
await browser.close();
console.log(problems.length ? `PROBLEMS\n${problems.join("\n")}` : "No problems");
process.exit(problems.length ? 1 : 0);
