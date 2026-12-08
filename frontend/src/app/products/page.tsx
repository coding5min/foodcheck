import type { Metadata } from "next";
import Link from "next/link";
import { BasisBadge } from "@/components/BasisBadge";
import { NutrientList } from "@/components/NutrientList";
import { listProducts } from "@/lib/api";
import { getI18n } from "@/lib/lang-server";

export const metadata: Metadata = { title: "Каталог" };

export default async function ProductsPage() {
  const [{ lang, t }, products] = await Promise.all([getI18n(), listProducts()]);
  return (
    <>
      <h1 className="page-title">{t.catalog.title}</h1>
      <p className="page-lead">{t.catalog.lead}</p>
      <div className="product-grid">
        {products.map((p) => (
          <article key={p.slug} className={`product-card cat-${p.category.slug}`} data-testid="product-card" data-slug={p.slug}>
            <div className="product-card-head">
              <span className="product-icon" aria-hidden="true">{p.category.icon}</span>
              <div>
                <div className="category-name">{p.category.name[lang]}</div>
                <h2 className="product-name">{p.name[lang]}</h2>
              </div>
            </div>
            <BasisBadge basis={p.basis} lang={lang} t={t} />
            <NutrientList product={p} lang={lang} t={t} />
            <p className="card-source">
              {t.product.source}: {p.source.name}
            </p>
            <div className="card-actions">
              <Link href={`/products/${p.slug}`} className="btn btn-primary">
                {t.catalog.details}
              </Link>
              <Link href={`/compare?a=${p.slug}`} className="btn btn-secondary">
                ⚖️ {t.catalog.compare}
              </Link>
            </div>
          </article>
        ))}
      </div>
    </>
  );
}
