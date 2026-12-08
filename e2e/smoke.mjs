// Browser smoke test of a running FoodCheck AI stack.
//
//   BASE_URL=http://localhost:8080 node smoke.mjs
//
// Options (env):
//   EXPECT_MODEL=ready|missing   what the scanner should report (default: ready)
//   TEST_IMAGES=../ml/data/test  folder with <label>/*.jpg photos for the scanner (optional)
//   SCREENSHOTS=dir              save screenshots there (optional)
//   CHROME=/usr/bin/google-chrome
//
// Uses the locally installed Google Chrome through playwright-core.

import { mkdir, readdir } from "node:fs/promises";
import path from "node:path";
import { chromium } from "playwright-core";

const BASE = (process.env.BASE_URL ?? "http://localhost:8080").replace(/\/$/, "");
const EXPECT_MODEL = process.env.EXPECT_MODEL ?? "ready";
const TEST_IMAGES = process.env.TEST_IMAGES;
const SHOTS = process.env.SCREENSHOTS;
const CHROME = process.env.CHROME ?? "/usr/bin/google-chrome";

const results = [];
async function check(name, fn) {
  try {
    const note = await fn();
    results.push({ ok: true, name, note });
    console.log(`✅ ${name}${note ? ` — ${note}` : ""}`);
  } catch (e) {
    results.push({ ok: false, name, note: e.message });
    console.log(`❌ ${name} — ${e.message.split("\n")[0]}`);
  }
}
function assert(cond, msg) {
  if (!cond) throw new Error(msg);
}
async function shot(page, name) {
  if (!SHOTS) return;
  await mkdir(SHOTS, { recursive: true });
  await page.screenshot({ path: path.join(SHOTS, `${name}.png`), fullPage: true });
}

// Records every camera stream so we can check it is released.
const trackStreams = () => {
  window.__streams = [];
  const orig = navigator.mediaDevices?.getUserMedia?.bind(navigator.mediaDevices);
  if (orig) {
    navigator.mediaDevices.getUserMedia = async (c) => {
      const s = await orig(c);
      window.__streams.push(s);
      return s;
    };
  }
};

const browser = await chromium.launch({
  executablePath: CHROME,
  headless: true,
  args: ["--use-fake-device-for-media-stream"],
});

try {
  // ---------------------------------------------------------------- pages
  const ctx = await browser.newContext({ viewport: { width: 1280, height: 900 }, locale: "kk-KZ" });
  const page = await ctx.newPage();
  const consoleErrors = [];
  page.on("pageerror", (e) => consoleErrors.push(e.message));

  await check("Главная: название, слоган, кнопка «Бастау»", async () => {
    await page.goto(`${BASE}/`);
    assert((await page.locator("h1").innerText()) === "FoodCheck AI", "h1");
    assert(await page.getByText("Тағамды таны, құрамын біл, дұрыс таңдау жаса!").first().isVisible(), "slogan");
    assert((await page.getByTestId("start").innerText()).includes("Бастау"), "button text");
    await shot(page, "01-home-kk");
  });

  await check("«Бастау» открывает каталог с 6 карточками", async () => {
    const desktopOverflow = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
    assert(desktopOverflow <= 0, `home overflow ${desktopOverflow}`);
    await page.getByTestId("start").click();
    await page.waitForURL(`${BASE}/products`);
    const n = await page.getByTestId("product-card").count();
    assert(n === 6, `cards: ${n}`);
    await shot(page, "02-catalog-kk");
    return `${n} карточек`;
  });

  await check("Карточки: 4 показателя с единицами, основа и источник", async () => {
    const cards = page.getByTestId("product-card");
    for (let i = 0; i < 6; i++) {
      const c = cards.nth(i);
      for (const k of ["sugar", "salt", "fat", "energy"]) {
        const txt = await c.getByTestId(`nutrient-${k}`).innerText();
        assert(/(\d|Дерек жоқ)/.test(txt) && /(г|ккал|Дерек жоқ)/.test(txt), `${k}: ${txt}`);
      }
    }
    const cola = page.locator('[data-slug="coca-cola-original"]');
    const basis = await cola.getByTestId("basis").innerText();
    assert(basis.includes("100 мл"), `cola basis: ${basis}`);
    const apple = await page.locator('[data-slug="apple-raw-usda"]').getByTestId("nutrient-salt").innerText();
    assert(apple.includes("натрийден"), `apple salt label: ${apple}`);
    return `кола: «${basis}», соль яблока помечена как пересчёт из натрия`;
  });

  await check("Меню: переходы на все четыре страницы", async () => {
    const seen = [];
    for (const [href, testText] of [
      ["/compare", "Өнімдерді салыстыру"],
      ["/scanner", "AI тағам сканері"],
      ["/products", "Өнімдер каталогы"],
      ["/", "FoodCheck AI"],
    ]) {
      await page.locator(`nav a[href="${href}"]`).click();
      await page.waitForURL(`${BASE}${href}`);
      await page.getByText(testText).first().waitFor();
      seen.push(href);
    }
    return seen.join(" → ");
  });

  await check("Карточка продукта: источник, ссылка, переход к сравнению", async () => {
    await page.goto(`${BASE}/products/yogurt-plain-whole-milk-usda`);
    const src = await page.getByTestId("source").innerText();
    assert(src.includes("FDC ID 171284"), "record");
    assert((await page.getByTestId("nutrient-salt").innerText()).includes("46 мг × 2,5 ÷ 1000"), "sodium formula");
    await page.getByTestId("compare-from-card").click();
    await page.waitForURL(/\/compare\?a=yogurt-plain-whole-milk-usda$/);
    assert((await page.getByTestId("select-a").inputValue()) === "yogurt-plain-whole-milk-usda", "preselected");
    await shot(page, "03-compare-from-card");
  });

  await check("Сравнение двух продуктов на 100 г: разница и полосы", async () => {
    await page.getByTestId("select-b").selectOption("milka-alpine-milk");
    await page.getByTestId("compare-submit").click();
    await page.waitForURL(/b=milka-alpine-milk/);
    const rows = page.locator("[data-testid^=row-]");
    assert((await rows.count()) === 4, "4 rows");
    for (const k of ["sugar", "salt", "fat", "energy"]) {
      assert((await page.getByTestId(`row-${k}`).getAttribute("data-status")) === "ok", `${k} status`);
    }
    const sugarDiff = await page.getByTestId("row-sugar").getByTestId("diff").innerText();
    assert(sugarDiff.includes("50,34"), `sugar diff: ${sugarDiff}`);
    assert((await page.locator(".bar-fill").count()) === 8, "8 bars");
    await shot(page, "04-compare-yogurt-milka");
    return `сахар: «${sugarDiff}»`;
  });

  await check("Разные основы (100 мл и 100 г): значения есть, разницы и полос нет", async () => {
    await page.goto(`${BASE}/compare?a=coca-cola-original&b=apple-raw-usda`);
    assert(await page.getByTestId("basis-warning").isVisible(), "warning");
    for (const k of ["sugar", "salt", "fat", "energy"]) {
      const row = page.getByTestId(`row-${k}`);
      assert((await row.getAttribute("data-status")) === "basis-differs", `${k}`);
      assert(!(await row.getByTestId("value-a").innerText()).includes("Дерек жоқ"), "value shown");
    }
    assert((await page.locator(".bar-fill").count()) === 0, "no bars");
    const d = await page.getByTestId("row-sugar").getByTestId("diff").innerText();
    await shot(page, "05-compare-ml-vs-g");
    return `«${d}»`;
  });

  await check("Сравнение продукта с самим собой отклоняется", async () => {
    await page.goto(`${BASE}/compare?a=banana-raw-usda&b=banana-raw-usda`);
    assert((await page.getByTestId("compare-message").innerText()).includes("екі түрлі"), "message");
    assert((await page.getByTestId("compare-result").count()) === 0, "no table");
  });

  await check("Переключение языка kk → ru → kk", async () => {
    await page.goto(`${BASE}/products`);
    await page.getByTestId("lang-switch").click();
    await page.getByText("Каталог продуктов").waitFor();
    assert((await page.locator("html").getAttribute("lang")) === "ru", "html lang");
    assert(await page.getByText("на 100 мл").first().isVisible(), "basis ru");
    await shot(page, "06-catalog-ru");
    await page.goto(`${BASE}/compare?a=coca-cola-original&b=lays-chips-nature`);
    await page.getByText("Основы измерения разные").first().waitFor();
    await page.getByTestId("lang-switch").click();
    await page.getByText("Өнімдер каталогы").or(page.getByText("Өнімдерді салыстыру")).first().waitFor();
  });

  await check("Неизвестный продукт → 404", async () => {
    const r = await page.goto(`${BASE}/products/does-not-exist`);
    assert(r.status() === 404, `status ${r.status()}`);
  });

  // ---------------------------------------------------------------- scanner
  await check(`Сканер: состояние модели = ${EXPECT_MODEL}`, async () => {
    await page.goto(`${BASE}/scanner`);
    const status = page.getByTestId("model-status");
    await page.waitForFunction(() => document.querySelector("[data-testid=model-status]")?.getAttribute("data-status") !== "loading", null, {
      timeout: 60000,
    });
    const s = await status.getAttribute("data-status");
    if (EXPECT_MODEL === "missing") {
      assert(s === "error", `status ${s}`);
      assert(await page.getByTestId("model-error").isVisible(), "error box");
      assert(await page.locator('a[href="/scanner/setup"]').first().isVisible(), "setup link");
      await shot(page, "07-scanner-model-missing");
      return (await page.getByTestId("model-error").innerText()).split("\n")[0];
    }
    assert(s === "ready", `status ${s}`);
    await shot(page, "07-scanner-ready");
  });

  await check("Страница проверки модели", async () => {
    await page.goto(`${BASE}/scanner/setup`);
    await page.waitForFunction(() => document.querySelector("[data-testid=model-check]")?.getAttribute("data-ready") !== "pending", null, {
      timeout: 60000,
    });
    const ready = await page.getByTestId("model-check").getAttribute("data-ready");
    assert(ready === (EXPECT_MODEL === "ready" ? "yes" : "no"), `ready=${ready}`);
    await shot(page, "08-setup");
    return (await page.getByTestId("model-check-summary").innerText()).trim();
  });

  if (EXPECT_MODEL === "ready") {
    await page.goto(`${BASE}/scanner`);
    await page.waitForFunction(() => document.querySelector("[data-testid=model-status]")?.getAttribute("data-status") === "ready", null, {
      timeout: 60000,
    });

    await check("Неподдерживаемый файл (.txt) → понятная ошибка", async () => {
      await page.getByTestId("file-input").setInputFiles({ name: "notes.txt", mimeType: "text/plain", buffer: Buffer.from("hello") });
      assert((await page.getByTestId("scanner-error").getAttribute("data-error")) === "unsupportedFile", "error kind");
      return await page.getByTestId("scanner-error").innerText();
    });

    await check("Повреждённый .jpg → ошибка открытия изображения", async () => {
      await page.getByTestId("file-input").setInputFiles({ name: "broken.jpg", mimeType: "image/jpeg", buffer: Buffer.from("not a jpeg") });
      await page.getByTestId("scanner-error").waitFor();
      assert((await page.getByTestId("scanner-error").getAttribute("data-error")) === "decodeFailed", "error kind");
    });

    if (TEST_IMAGES) {
      const labels = (await readdir(TEST_IMAGES)).sort();
      for (const label of labels) {
        const files = (await readdir(path.join(TEST_IMAGES, label))).sort().slice(0, 2);
        for (const f of files) {
          await check(`Загрузка фото (тест, вне обучения): ${label}/${f}`, async () => {
            await page.getByTestId("file-input").setInputFiles(path.join(TEST_IMAGES, label, f));
            await page.getByTestId("result").waitFor({ timeout: 30000 });
            assert(await page.getByTestId("preview").isVisible(), "preview");
            const got = await page.getByTestId("result").getAttribute("data-label");
            const confident = (await page.getByTestId("result").getAttribute("data-confident")) === "yes";
            const conf = await page.getByTestId("confidence").innerText();
            if (confident) {
              const href = await page.getByTestId("open-card").getAttribute("href");
              assert(href.startsWith("/products/"), "card link");
            } else {
              assert(await page.getByTestId("low-confidence").isVisible(), "low-confidence message");
            }
            if (label === labels[0] && f === files[0]) await shot(page, "09-scanner-result");
            return `модель: ${got} (${conf})${confident ? "" : ", ниже порога → «не удалось уверенно определить»"}${got === label ? "" : " — ОШИБКА"}`;
          });
        }
      }

      await check("Кнопка карточки после уверенного распознавания открывает карточку образца", async () => {
        // Find a test photo the model recognises above the threshold.
        let href = null;
        for (const label of labels) {
          for (const f of (await readdir(path.join(TEST_IMAGES, label))).sort()) {
            await page.getByTestId("file-input").setInputFiles(path.join(TEST_IMAGES, label, f));
            await page.getByTestId("result").waitFor({ timeout: 30000 });
            if ((await page.getByTestId("open-card").count()) > 0) {
              href = await page.getByTestId("open-card").getAttribute("href");
              break;
            }
          }
          if (href) break;
        }
        assert(href, "no confident prediction on any test photo");
        const link = page.getByTestId("open-card");
        await link.click();
        await page.waitForURL(`${BASE}${href}`);
        assert(await page.getByTestId("product-detail").isVisible(), "detail");
        return href;
      });
    }
  }

  await check("Нет JS-ошибок на страницах", async () => {
    assert(consoleErrors.length === 0, consoleErrors.join("; "));
  });
  await ctx.close();

  // ---------------------------------------------------------------- camera
  if (EXPECT_MODEL === "ready") {
    await check("Камера: отказ в разрешении → сообщение", async () => {
      const c = await browser.newContext({ locale: "kk-KZ" });
      const p = await c.newPage();
      await p.goto(`${BASE}/scanner`);
      // Deny explicitly (what a user's "Block" does).
      await c.grantPermissions([], { origin: BASE });
      await p.evaluate(() => {
        const err = new DOMException("Permission denied", "NotAllowedError");
        navigator.mediaDevices.getUserMedia = () => Promise.reject(err);
      });
      await p.waitForFunction(() => document.querySelector("[data-testid=model-status]")?.getAttribute("data-status") === "ready", null, {
        timeout: 60000,
      });
      await p.getByTestId("camera-on").click();
      await p.getByTestId("scanner-error").waitFor();
      const kind = await p.getByTestId("scanner-error").getAttribute("data-error");
      assert(kind === "cameraDenied", `kind ${kind}`);
      await shot(p, "10-camera-denied");
      const text = await p.getByTestId("scanner-error").innerText();
      await c.close();
      return text;
    });

    await check("Камера: отказ без подмены API (Chrome headless, разрешение не выдано)", async () => {
      const c = await browser.newContext({ locale: "kk-KZ" });
      const p = await c.newPage();
      await p.goto(`${BASE}/scanner`);
      await p.waitForFunction(() => document.querySelector("[data-testid=model-status]")?.getAttribute("data-status") === "ready", null, {
        timeout: 60000,
      });
      await p.getByTestId("camera-on").click();
      const outcome = await Promise.race([
        p.getByTestId("scanner-error").waitFor({ timeout: 15000 }).then(() => "error"),
        p.getByTestId("capture").waitFor({ timeout: 15000 }).then(() => "granted"),
      ]);
      const kind = outcome === "error" ? await p.getByTestId("scanner-error").getAttribute("data-error") : "granted";
      await c.close();
      assert(kind === "cameraDenied", `outcome ${kind}`);
      return "NotAllowedError → cameraDenied";
    });

    await check("Камера: включение, снимок, поток освобождается", async () => {
      const c = await browser.newContext({ locale: "kk-KZ", permissions: ["camera"] });
      await c.addInitScript(trackStreams);
      const p = await c.newPage();
      await p.goto(`${BASE}/scanner`);
      await p.waitForFunction(() => document.querySelector("[data-testid=model-status]")?.getAttribute("data-status") === "ready", null, {
        timeout: 60000,
      });
      // 1) open and close
      await p.getByTestId("camera-on").click();
      await p.getByTestId("capture").waitFor();
      await p.waitForFunction(() => document.querySelector("video")?.videoWidth > 0);
      await p.getByTestId("camera-off").click();
      const afterClose = await p.evaluate(() => window.__streams.flatMap((s) => s.getTracks().map((t) => t.readyState)));
      assert(afterClose.length > 0 && afterClose.every((s) => s === "ended"), `after close: ${afterClose}`);
      // 2) open and capture
      await p.getByTestId("camera-on").click();
      await p.getByTestId("capture").waitFor();
      await p.waitForFunction(() => document.querySelector("video")?.videoWidth > 0);
      await p.getByTestId("capture").click();
      await p.getByTestId("result").waitFor({ timeout: 30000 });
      const afterCapture = await p.evaluate(() => window.__streams.flatMap((s) => s.getTracks().map((t) => t.readyState)));
      assert(afterCapture.every((s) => s === "ended"), `after capture: ${afterCapture}`);
      const label = await p.getByTestId("result").getAttribute("data-label");
      const conf = await p.getByTestId("confidence").innerText();
      const confident = await p.getByTestId("result").getAttribute("data-confident");
      await shot(p, "11-camera-capture");
      await c.close();
      return `треки после закрытия и после снимка: ended; кадр фейковой камеры Chrome → ${label} ${conf}, уверенно: ${confident}`;
    });
  }

  await check("Десктоп 1280 px: без горизонтальной прокрутки", async () => {
    const c = await browser.newContext({ viewport: { width: 1280, height: 900 }, locale: "kk-KZ" });
    const p = await c.newPage();
    const bad = [];
    for (const u of ["/", "/products", "/compare?a=yogurt-plain-whole-milk-usda&b=milka-alpine-milk", "/scanner", "/scanner/setup", "/products/coca-cola-original"]) {
      await p.goto(`${BASE}${u}`);
      const overflow = await p.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
      if (overflow > 0) bad.push(`${u} (+${overflow}px)`);
    }
    await c.close();
    assert(bad.length === 0, bad.join(", "));
  });

  // ---------------------------------------------------------------- mobile
  await check("Мобильная ширина 390 px: без горизонтальной прокрутки", async () => {
    const c = await browser.newContext({ viewport: { width: 390, height: 844 }, isMobile: true, hasTouch: true, locale: "kk-KZ" });
    const p = await c.newPage();
    const bad = [];
    for (const u of ["/", "/products", "/compare?a=milka-alpine-milk&b=lays-chips-nature", "/scanner", "/products/coca-cola-original"]) {
      await p.goto(`${BASE}${u}`);
      // With isMobile the layout viewport grows to fit wide content, so compare with the device width.
      const overflow = await p.evaluate(() => document.documentElement.scrollWidth - 390);
      if (overflow > 1) bad.push(`${u} (+${overflow}px)`);
      await shot(p, `12-mobile${u.replace(/[/?=&]+/g, "_")}`);
    }
    await c.close();
    assert(bad.length === 0, bad.join(", "));
  });
} finally {
  await browser.close();
}

const failed = results.filter((r) => !r.ok);
console.log(`\n${results.length - failed.length}/${results.length} checks passed`);
process.exit(failed.length ? 1 : 0);
