// Mirrors the Go API (backend/internal/catalog/model.go).

export type Lang = "kk" | "ru";

export interface Localized {
  kk: string;
  ru: string;
}

export type NutrientKey = "sugar" | "salt" | "fat" | "energy";

export interface Nutrient {
  /** null = the source has no value («Данных нет»). */
  value: number | null;
  unit: "g" | "kcal";
  method?: "source" | "sodium_x2.5";
  sodiumMg?: number;
}

export interface Basis {
  amount: number;
  unit: "g" | "ml";
}

export interface Product {
  slug: string;
  category: { slug: string; name: Localized; icon: string };
  name: Localized;
  brand: string | null;
  basis: Basis;
  nutrients: Record<NutrientKey, Nutrient>;
  source: {
    kind: "label" | "database";
    name: string;
    record: string;
    url: string;
    labelImageUrl: string | null;
    note: Localized;
    retrievedAt: string;
  };
}

export const NUTRIENT_KEYS: NutrientKey[] = ["sugar", "salt", "fat", "energy"];
