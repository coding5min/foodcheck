import type { Metadata } from "next";
import Link from "next/link";
import { notFound } from "next/navigation";
import { BasisBadge } from "@/components/BasisBadge";
import { NutrientList } from "@/components/NutrientList";
import { getProduct } from "@/lib/api";
import { getI18n } from "@/lib/lang-server";

type Props = { params: Promise<{ slug: string }> };

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { slug } = await params;
  const p = await getProduct(slug).catch(() => null);
  return { title: p ? p.name.ru : "FoodCheck AI" };
}

export default async function ProductPage({ params }: Props) {
  const { slug } = await params;
  const [{ lang, t }, p] = await Promise.all([getI18n(), getProduct(slug)]);
  if (!p) notFound();

  return (
    <>
      <Link href="/products" className="back-link">
        {t.product.back}
      </Link>
      <article className={`product-detail cat-${p.category.slug}`} data-testid="product-detail" data-slug={p.slug}>
        <header className="product-detail-head">
          <span className="product-icon product-icon-xl" aria-hidden="true">{p.category.icon}</span>
          <div>
            <div className="category-name">
              {t.product.category}: {p.category.name[lang]}
            </div>
            <h1 className="page-title">{p.name[lang]}</h1>
            {p.brand && (
              <div className="muted">
                {t.product.brand}: {p.brand}
              </div>
            )}
          </div>
        </header>

        <section className="panel">
          <h2>
            {t.product.values} <BasisBadge basis={p.basis} lang={lang} t={t} />
          </h2>
          {p.basis.unit === "ml" && <p className="note note-warn">{t.product.mlNote}</p>}
          <NutrientList product={p} lang={lang} t={t} large />
          <Link href={`/compare?a=${p.slug}`} className="btn btn-secondary btn-lg" data-testid="compare-from-card">
            ⚖️ {t.product.compareWith}
          </Link>
        </section>

        <section className="panel source-panel" data-testid="source">
          <h2>{t.product.source}</h2>
          <dl className="source-list">
            <div>
              <dt>{t.product.source}</dt>
              <dd>
                {p.source.name} — {t.product.sourceKind[p.source.kind]}
              </dd>
            </div>
            <div>
              <dt>{t.product.record}</dt>
              <dd>{p.source.record}</dd>
            </div>
            <div>
              <dt>{t.product.retrieved}</dt>
              <dd>{p.source.retrievedAt}</dd>
            </div>
          </dl>
          <p className="note">{p.source.note[lang]}</p>
          <div className="card-actions">
            <a href={p.source.url} target="_blank" rel="noopener noreferrer" className="btn btn-ghost">
              🔗 {t.product.open}
            </a>
            {p.source.labelImageUrl && (
              <a href={p.source.labelImageUrl} target="_blank" rel="noopener noreferrer" className="btn btn-ghost">
                🏷️ {t.product.labelPhoto}
              </a>
            )}
          </div>
        </section>
      </article>
    </>
  );
}
