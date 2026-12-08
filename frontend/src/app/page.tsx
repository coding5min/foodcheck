import Link from "next/link";
import { getI18n } from "@/lib/lang-server";

export default async function HomePage() {
  const { t } = await getI18n();
  return (
    <>
      <section className="hero">
        <div className="hero-emoji" aria-hidden="true">🍎🍫🥤🍌🥛🍟</div>
        <h1 className="hero-title">FoodCheck AI</h1>
        <p className="hero-slogan">{t.home.slogan}</p>
        <p className="hero-lead">{t.home.lead}</p>
        <Link href="/products" className="btn btn-primary btn-xl" data-testid="start">
          {t.home.start} →
        </Link>
      </section>

      <section className="feature-grid">
        {t.home.features.map((f) => (
          <Link key={f.href} href={f.href} className="feature-card">
            <span className="feature-icon" aria-hidden="true">{f.icon}</span>
            <h2>{f.title}</h2>
            <p>{f.text}</p>
          </Link>
        ))}
      </section>

      <section className="panel">
        <h2>{t.home.howTitle}</h2>
        <ol className="steps">
          {t.home.how.map((s, i) => (
            <li key={i}>{s}</li>
          ))}
        </ol>
      </section>
    </>
  );
}
