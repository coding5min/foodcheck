import type { Metadata } from "next";
import Link from "next/link";
import { BasisBadge } from "@/components/BasisBadge";
import { listProducts } from "@/lib/api";
import { compareProducts, sameBasis, type CompareRow } from "@/lib/compare";
import type { Dict } from "@/lib/i18n";
import { fmtBasis, fmtNumber, fmtNutrient, unitLabel } from "@/lib/format";
import { getI18n } from "@/lib/lang-server";
import type { Lang, Product } from "@/lib/types";

export const metadata: Metadata = { title: "Салыстыру / Сравнение" };

type Props = { searchParams: Promise<{ a?: string | string[]; b?: string | string[] }> };

function one(v: string | string[] | undefined): string {
  return (Array.isArray(v) ? v[0] : v) ?? "";
}

export default async function ComparePage({ searchParams }: Props) {
  const sp = await searchParams;
  const aSlug = one(sp.a);
  const bSlug = one(sp.b);
  const [{ lang, t }, products] = await Promise.all([getI18n(), listProducts()]);
  const a = products.find((p) => p.slug === aSlug);
  const b = products.find((p) => p.slug === bSlug);

  let message: string | null = null;
  if ((aSlug && !a) || (bSlug && !b)) message = t.compare.unknown;
  else if (!a || !b) message = t.compare.pickTwo;
  else if (a.slug === b.slug) message = t.compare.sameProduct;

  const ready = a && b && a.slug !== b.slug ? { a, b } : null;

  return (
    <>
      <h1 className="page-title">{t.compare.title}</h1>
      <p className="page-lead">{t.compare.lead}</p>

      <form className="compare-form panel" method="get" action="/compare" data-testid="compare-form">
        <label>
          <span>{t.compare.first}</span>
          <select name="a" defaultValue={a?.slug ?? ""} required data-testid="select-a">
            <option value="" disabled>
              {t.compare.choose}
            </option>
            {products.map((p) => (
              <option key={p.slug} value={p.slug}>
                {p.category.icon} {p.name[lang]}
              </option>
            ))}
          </select>
        </label>
        <label>
          <span>{t.compare.second}</span>
          <select name="b" defaultValue={b?.slug ?? ""} required data-testid="select-b">
            <option value="" disabled>
              {t.compare.choose}
            </option>
            {products.map((p) => (
              <option key={p.slug} value={p.slug} disabled={p.slug === a?.slug}>
                {p.category.icon} {p.name[lang]}
              </option>
            ))}
          </select>
        </label>
        <div className="compare-form-actions">
          <button type="submit" className="btn btn-primary btn-lg" data-testid="compare-submit">
            ⚖️ {t.compare.submit}
          </button>
          {ready && (
            <Link href={`/compare?a=${ready.b.slug}&b=${ready.a.slug}`} className="btn btn-ghost">
              ⇄ {t.compare.swap}
            </Link>
          )}
        </div>
      </form>

      {message && (
        <p className={a && b ? "note note-warn" : "note"} role="status" data-testid="compare-message">
          {message}
        </p>
      )}

      {ready && <CompareTable a={ready.a} b={ready.b} lang={lang} t={t} />}
    </>
  );
}

function CompareTable({ a, b, lang, t }: { a: Product; b: Product; lang: Lang; t: Dict }) {
  const rows = compareProducts(a, b);
  const basisOk = sameBasis(a.basis, b.basis);
  return (
    <section className="panel compare-result" data-testid="compare-result">
      <div className="compare-heads">
        {[a, b].map((p, i) => (
          <Link key={p.slug} href={`/products/${p.slug}`} className={`compare-head side-${i === 0 ? "a" : "b"}`}>
            <span className="product-icon" aria-hidden="true">{p.category.icon}</span>
            <span>
              <strong>{p.name[lang]}</strong>
              <BasisBadge basis={p.basis} lang={lang} t={t} />
            </span>
          </Link>
        ))}
      </div>

      {!basisOk && (
        <p className="note note-warn" data-testid="basis-warning">
          {t.compare.basisWarning}
        </p>
      )}

      <div className="compare-rows">
        {rows.map((row) => (
          <Row key={row.key} row={row} a={a} b={b} lang={lang} t={t} />
        ))}
      </div>
      {basisOk && <p className="muted small">{t.compare.scaleNote}</p>}
    </section>
  );
}

function Row({ row, a, b, lang, t }: { row: CompareRow; a: Product; b: Product; lang: Lang; t: Dict }) {
  const unit = unitLabel(row.a.unit, t);
  const sides = [
    { p: a, n: row.a, bar: row.barA, side: "a" },
    { p: b, n: row.b, bar: row.barB, side: "b" },
  ] as const;

  let diffText: string;
  if (row.status === "basis-differs") diffText = t.compare.basisDiffers(fmtBasis(a.basis, lang, t), fmtBasis(b.basis, lang, t));
  else if (row.status === "missing") diffText = t.compare.missing;
  else if (row.larger === "equal") diffText = t.compare.equal;
  else {
    const winner = row.larger === "a" ? a : b;
    diffText = `${t.compare.difference}: ${fmtNumber(Math.abs(row.diff!), lang)} ${unit} · ${t.compare.more}: ${winner.name[lang]}`;
  }

  return (
    <div className={`compare-row status-${row.status}`} data-testid={`row-${row.key}`} data-status={row.status}>
      <div className="compare-row-title">
        {t.nutrients[row.key]} <span className="muted">({unit})</span>
      </div>
      {sides.map(({ p, n, bar, side }) => (
        <div key={side} className={`compare-cell side-${side}`}>
          <div className="compare-cell-label">
            <span aria-hidden="true">{p.category.icon}</span>
            <span className="compare-value" data-testid={`value-${side}`}>
              {fmtNutrient(n, lang, t)}
            </span>
            <span className="muted small">/ {fmtBasis(p.basis, lang, t)}</span>
          </div>
          {bar !== undefined && (
            <div className="bar-track" aria-hidden="true">
              <div className="bar-fill" style={{ width: `${Math.max(bar, n.value ? 1.5 : 0)}%` }} />
            </div>
          )}
          {n.method === "sodium_x2.5" && n.sodiumMg !== undefined && (
            <small className="derived">{t.saltFromSodium(fmtNumber(n.sodiumMg, lang))}</small>
          )}
        </div>
      ))}
      <div className={row.status === "ok" ? "compare-diff" : "compare-diff compare-diff-skip"} data-testid="diff">
        {diffText}
      </div>
    </div>
  );
}
