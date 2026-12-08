// Explicit mapping: Teachable Machine class label → catalog product slug.
// Safe to import in client components (no environment access here).
//
// Labels are compared after trim + lower-case, so "Chips" matches "chips".
// When you train your own model, name the six classes exactly like the keys.
export const LABEL_TO_SLUG: Readonly<Record<string, string>> = {
  chips: "lays-chips-nature",
  chocolate: "milka-alpine-milk",
  soda: "coca-cola-original",
  apple: "apple-raw-usda",
  banana: "banana-raw-usda",
  yogurt: "yogurt-plain-whole-milk-usda",
};

export function normalizeLabel(label: string): string {
  return label.trim().toLowerCase();
}
