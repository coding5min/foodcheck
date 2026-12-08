import type { Basis, Nutrient, NutrientKey, Product } from "./types.ts";
import { NUTRIENT_KEYS } from "./types.ts";

export type RowStatus = "ok" | "basis-differs" | "missing";

export interface CompareRow {
  key: NutrientKey;
  a: Nutrient;
  b: Nutrient;
  status: RowStatus;
  /** a − b, only when status === "ok". */
  diff?: number;
  larger?: "a" | "b" | "equal";
  /** Bar widths 0–100 on this row's own scale (largest value = 100). Only when status === "ok". */
  barA?: number;
  barB?: number;
}

export function sameBasis(x: Basis, y: Basis): boolean {
  return x.amount === y.amount && x.unit === y.unit;
}

/** Removes float noise such as 55 − 0.5 = 54.49999… */
export function round4(n: number): number {
  return Math.round(n * 10000) / 10000;
}

export function compareRow(key: NutrientKey, a: Product, b: Product): CompareRow {
  const na = a.nutrients[key];
  const nb = b.nutrients[key];
  const row: CompareRow = { key, a: na, b: nb, status: "ok" };
  if (!sameBasis(a.basis, b.basis)) {
    row.status = "basis-differs";
    return row;
  }
  if (na.value === null || nb.value === null) {
    row.status = "missing";
    return row;
  }
  const diff = round4(na.value - nb.value);
  row.diff = diff;
  row.larger = diff > 0 ? "a" : diff < 0 ? "b" : "equal";
  const max = Math.max(na.value, nb.value);
  row.barA = max > 0 ? (na.value / max) * 100 : 0;
  row.barB = max > 0 ? (nb.value / max) * 100 : 0;
  return row;
}

export function compareProducts(a: Product, b: Product): CompareRow[] {
  return NUTRIENT_KEYS.map((k) => compareRow(k, a, b));
}
