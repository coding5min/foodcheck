import type { Dict } from "@/lib/i18n";
import { fmtNumber, fmtNutrient } from "@/lib/format";
import { NUTRIENT_KEYS, type Lang, type Product } from "@/lib/types";

/** Sugar, salt, fat and energy of one product, with units. */
export function NutrientList({ product, lang, t, large = false }: { product: Product; lang: Lang; t: Dict; large?: boolean }) {
  return (
    <dl className={large ? "nutrients nutrients-large" : "nutrients"}>
      {NUTRIENT_KEYS.map((key) => {
        const n = product.nutrients[key];
        return (
          <div key={key} className={`nutrient nutrient-${key}`} data-testid={`nutrient-${key}`}>
            <dt>{t.nutrients[key]}</dt>
            <dd className={n.value === null ? "no-data" : undefined}>
              {fmtNutrient(n, lang, t)}
              {n.method === "sodium_x2.5" && n.sodiumMg !== undefined && (
                <small className="derived" title={t.saltFromSodium(fmtNumber(n.sodiumMg, lang))}>
                  {large ? t.saltFromSodium(fmtNumber(n.sodiumMg, lang)) : `* ${t.saltFromSodiumShort}`}
                </small>
              )}
            </dd>
          </div>
        );
      })}
    </dl>
  );
}
