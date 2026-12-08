import type { Dict } from "./i18n.ts";
import type { Basis, Lang, Nutrient } from "./types.ts";

const locales: Record<Lang, string> = { kk: "kk-KZ", ru: "ru-RU" };

export function fmtNumber(n: number, lang: Lang, maxFractionDigits = 4): string {
  return new Intl.NumberFormat(locales[lang], { maximumFractionDigits: maxFractionDigits }).format(n);
}

export function fmtPercent(p: number, lang: Lang): string {
  return new Intl.NumberFormat(locales[lang], { style: "percent", maximumFractionDigits: 1 }).format(p);
}

export function unitLabel(unit: string, t: Dict): string {
  return (t.units as Record<string, string>)[unit] ?? unit;
}

/** "10,6 г" or "Данных нет". */
export function fmtNutrient(n: Nutrient, lang: Lang, t: Dict): string {
  if (n.value === null) return t.noData;
  return `${fmtNumber(n.value, lang)} ${unitLabel(n.unit, t)}`;
}

/** "100 г" / "100 мл". */
export function fmtBasis(b: Basis, lang: Lang, t: Dict): string {
  return `${fmtNumber(b.amount, lang)} ${unitLabel(b.unit, t)}`;
}

/** "на 100 мл" / "әр 100 мл үшін". */
export function fmtPer(b: Basis, lang: Lang, t: Dict): string {
  return t.per(fmtNumber(b.amount, lang), unitLabel(b.unit, t));
}
