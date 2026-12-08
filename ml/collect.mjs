// Downloads openly licensed food photos from Wikimedia Commons and splits them
// into train / test sets. The split is grouped by author: every photo of one
// author goes to the same side, so test photos come from people whose photos
// were never used for training (reduces near-duplicate leakage).
//
//   node collect.mjs            → data/<split>/<label>/*.jpg + data/manifest.json
//
// Polite to Wikimedia: one API call per category, sequential thumbnail
// downloads with a pause, honours Retry-After on HTTP 429.

import { createHash } from "node:crypto";
import { mkdir, writeFile, readFile, access } from "node:fs/promises";
import path from "node:path";

const UA = "FoodCheckSchoolPrototype/0.1 (educational school project; https://commons.wikimedia.org/wiki/Commons:Reusing_content_outside_Wikimedia)";
const API = "https://commons.wikimedia.org/w/api.php";
const DATA = path.resolve(import.meta.dirname, "data");
const PER_CLASS = Number(process.env.PER_CLASS ?? 100);
const TEST_SHARE = 0.22;
const THUMB = 330;

// label → Commons categories (files directly in the category, no recursion).
export const SOURCES = {
  chips: ["Potato chips", "Lay's", "Pringles"],
  chocolate: ["Chocolate bars", "Milk chocolate", "Chocolate tablets"],
  soda: ["Coca-Cola bottles", "Coca-Cola cans", "Cola", "Soft drink cans", "Pepsi"],
  apple: ["Red apples", "Green apples", "Apples"],
  banana: ["Bananas"],
  yogurt: ["Yogurt", "Yogurt in containers", "Greek yogurt", "Yogurt cups"],
};

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function get(url, { binary = false, tries = 6 } = {}) {
  for (let i = 0; i < tries; i++) {
    let res;
    try {
      res = await fetch(url, { headers: { "User-Agent": UA }, signal: AbortSignal.timeout(30000) });
    } catch (e) {
      if (i === tries - 1) throw e;
      await sleep(5000);
      continue;
    }
    if (res.status === 429 || res.status >= 500) {
      const wait = Math.max(Number(res.headers.get("retry-after")) || 0, 15 * (i + 1)) * 1000;
      console.warn(`  HTTP ${res.status}, waiting ${wait / 1000}s`);
      await sleep(wait);
      continue;
    }
    if (!res.ok) throw new Error(`HTTP ${res.status} ${url}`);
    return binary ? Buffer.from(await res.arrayBuffer()) : res.json();
  }
  throw new Error(`gave up: ${url}`);
}

function stripHtml(s = "") {
  return s.replace(/<[^>]*>/g, "").replace(/\s+/g, " ").trim();
}

async function listCategory(cat) {
  const out = [];
  let cont = {};
  do {
    const params = new URLSearchParams({
      action: "query",
      format: "json",
      generator: "categorymembers",
      gcmtitle: `Category:${cat}`,
      gcmtype: "file",
      gcmlimit: "50",
      prop: "imageinfo",
      iiprop: "url|mime|size|extmetadata",
      iiextmetadatafilter: "LicenseShortName|Artist|LicenseUrl",
      iiurlwidth: String(THUMB),
      ...cont,
    });
    const body = await get(`${API}?${params}`);
    for (const page of Object.values(body.query?.pages ?? {})) {
      const ii = page.imageinfo?.[0];
      if (out.some((o) => o.title === page.title)) continue;
      if (!ii || !["image/jpeg", "image/png"].includes(ii.mime)) continue;
      if (ii.width < 200 || ii.height < 200) continue;
      const md = ii.extmetadata ?? {};
      out.push({
        title: page.title,
        page: ii.descriptionurl,
        thumb: ii.thumburl,
        license: stripHtml(md.LicenseShortName?.value) || "unknown",
        licenseUrl: md.LicenseUrl?.value ?? null,
        artist: stripHtml(md.Artist?.value) || "unknown",
      });
    }
    cont = body.continue ?? null;
    await sleep(3000);
  } while (cont && out.length < 600);
  return out;
}

function h(s) {
  return createHash("sha1").update(s).digest("hex");
}

async function exists(p) {
  try {
    await access(p);
    return true;
  } catch {
    return false;
  }
}

async function main() {
  const manifest = { createdAt: new Date().toISOString(), source: "Wikimedia Commons", perClass: PER_CLASS, items: [] };
  const seen = new Set();
  for (const [label, cats] of Object.entries(SOURCES)) {
    let candidates = [];
    for (const cat of cats) {
      try {
        const files = await listCategory(cat);
        console.log(`${label}: Category:${cat} → ${files.length} files`);
        candidates.push(...files.map((f) => ({ ...f, category: cat })));
      } catch (e) {
        console.warn(`${label}: Category:${cat} failed: ${e.message}`);
      }
    }
    // A file can sit in several categories / classes: keep its first occurrence only.
    candidates = candidates.filter((c) => !seen.has(c.title) && seen.add(c.title));
    // Deterministic shuffle, then cap per class and per author (max 6 per author).
    candidates.sort((a, b) => h(a.title).localeCompare(h(b.title)));
    const perArtist = new Map();
    const picked = [];
    for (const c of candidates) {
      const n = perArtist.get(c.artist) ?? 0;
      if (n >= 6) continue;
      perArtist.set(c.artist, n + 1);
      picked.push(c);
      if (picked.length >= PER_CLASS) break;
    }
    // Author-grouped split.
    const artists = [...new Set(picked.map((p) => p.artist))].sort((a, b) => h(label + a).localeCompare(h(label + b)));
    const testArtists = new Set();
    let testCount = 0;
    for (const a of artists) {
      if (testCount >= picked.length * TEST_SHARE) break;
      testArtists.add(a);
      testCount += picked.filter((p) => p.artist === a).length;
    }
    const jobs = picked.map((p) => {
      const split = testArtists.has(p.artist) ? "test" : "train";
      const ext = p.thumb.toLowerCase().includes(".png") ? "png" : "jpg";
      return { p, split, file: path.join(split, label, `${h(p.title).slice(0, 16)}.${ext}`) };
    });
    // Three downloads at a time, each worker pausing between requests.
    let next = 0;
    const worker = async () => {
      while (next < jobs.length) {
        const { p, split, file } = jobs[next++];
        const abs = path.join(DATA, file);
        await mkdir(path.dirname(abs), { recursive: true });
        if (!(await exists(abs))) {
          try {
            await writeFile(abs, await get(p.thumb, { binary: true }));
            await sleep(500);
          } catch (e) {
            console.warn(`  skip ${p.title}: ${e.message}`);
            continue;
          }
        }
        manifest.items.push({ label, split, file, ...p });
      }
    };
    await Promise.all([worker(), worker(), worker()]);
    const counts = manifest.items.filter((i) => i.label === label);
    console.log(`${label}: train ${counts.filter((i) => i.split === "train").length}, test ${counts.filter((i) => i.split === "test").length}`);
    await writeFile(path.join(DATA, "manifest.json"), JSON.stringify(manifest, null, 2));
  }
  console.log("done");
}

if (process.argv[1] === import.meta.filename) {
  await main();
}
