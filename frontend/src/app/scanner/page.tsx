import type { Metadata } from "next";
import Link from "next/link";
import { Scanner, type ScannerCategory } from "@/components/Scanner";
import { getScannerConfig } from "@/config/scanner";
import { listProducts } from "@/lib/api";
import { getI18n } from "@/lib/lang-server";

export const metadata: Metadata = { title: "AI Food Scanner" };

export default async function ScannerPage() {
  const { lang, t } = await getI18n();
  const config = getScannerConfig();
  // Category names come from the same catalog API. If the API is down the
  // scanner still works and shows raw model labels.
  const products = await listProducts().catch(() => []);
  const categories: Record<string, ScannerCategory> = {};
  for (const p of products) categories[p.slug] = { slug: p.category.slug, icon: p.category.icon, name: p.category.name };

  return (
    <>
      <h1 className="page-title">📷 {t.scanner.title}</h1>
      <p className="page-lead">{t.scanner.lead}</p>
      <div className="explain-grid">
        <p className="note">
          <strong>🤖 → 🗂️</strong> {t.scanner.explain}
        </p>
        <p className="note note-ok">🔒 {t.scanner.privacy}</p>
      </div>
      <Scanner
        lang={lang}
        modelUrl={config.modelUrl}
        threshold={config.threshold}
        labelToSlug={config.labelToSlug}
        categories={categories}
      />
      <p className="muted small">
        <Link href="/scanner/setup">🛠️ {t.scanner.setupLink}</Link>
      </p>
    </>
  );
}
