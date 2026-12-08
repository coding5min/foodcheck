// Run with: npm test  (Node ≥ 22.18 strips TypeScript types natively)
import { test } from "node:test";
import assert from "node:assert/strict";
import { compareProducts, compareRow } from "./compare.ts";
import type { Product } from "./types.ts";

function product(slug: string, unit: "g" | "ml", values: Partial<Record<"sugar" | "salt" | "fat" | "energy", number | null>>): Product {
  const n = (v: number | null | undefined, u: "g" | "kcal") => ({ value: v ?? null, unit: u });
  return {
    slug,
    category: { slug, name: { kk: slug, ru: slug }, icon: "" },
    name: { kk: slug, ru: slug },
    brand: null,
    basis: { amount: 100, unit },
    nutrients: {
      sugar: n(values.sugar, "g"),
      salt: n(values.salt, "g"),
      fat: n(values.fat, "g"),
      energy: n(values.energy, "kcal"),
    },
    source: { kind: "database", name: "", record: "", url: "", labelImageUrl: null, note: { kk: "", ru: "" }, retrievedAt: "" },
  };
}

test("same basis: numeric difference and own-scale bars", () => {
  const choc = product("choc", "g", { sugar: 55, salt: 0.28, fat: 31, energy: 539 });
  const chips = product("chips", "g", { sugar: 0.5, salt: 0.65, fat: 29, energy: 513 });
  const rows = compareProducts(choc, chips);
  const sugar = rows.find((r) => r.key === "sugar")!;
  assert.equal(sugar.status, "ok");
  assert.equal(sugar.diff, 54.5);
  assert.equal(sugar.larger, "a");
  assert.equal(sugar.barA, 100);
  assert.ok(Math.abs(sugar.barB! - (0.5 / 55) * 100) < 1e-9);
  const salt = rows.find((r) => r.key === "salt")!;
  assert.equal(salt.larger, "b");
  assert.equal(salt.barB, 100); // salt has its own scale, independent of sugar
  assert.equal(salt.diff, -0.37);
});

test("different basis (100 g vs 100 ml): no difference, no bars", () => {
  const cola = product("cola", "ml", { sugar: 10.6, salt: 0, fat: 0, energy: 42 });
  const apple = product("apple", "g", { sugar: 10.39, salt: 0.0025, fat: 0.17, energy: 52 });
  for (const row of compareProducts(cola, apple)) {
    assert.equal(row.status, "basis-differs");
    assert.equal(row.diff, undefined);
    assert.equal(row.barA, undefined);
    assert.equal(row.a.value !== null, true); // values are still shown
  }
});

test("missing value: row skipped, others computed", () => {
  const a = product("a", "g", { sugar: null, energy: 100 });
  const b = product("b", "g", { sugar: 5, energy: 50 });
  assert.equal(compareRow("sugar", a, b).status, "missing");
  assert.equal(compareRow("sugar", a, b).diff, undefined);
  assert.equal(compareRow("energy", a, b).diff, 50);
});

test("zero vs zero is equal, bars 0", () => {
  const a = product("a", "g", { fat: 0 });
  const b = product("b", "g", { fat: 0 });
  const r = compareRow("fat", a, b);
  assert.equal(r.status, "ok");
  assert.equal(r.larger, "equal");
  assert.equal(r.barA, 0);
});
