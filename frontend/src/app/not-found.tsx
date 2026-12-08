import Link from "next/link";
import { getI18n } from "@/lib/lang-server";

export default async function NotFound() {
  const { t } = await getI18n();
  return (
    <section className="panel center">
      <div className="big-emoji" aria-hidden="true">🤔</div>
      <h1>{t.errorPage.notFound}</h1>
      <Link href="/" className="btn btn-primary">
        {t.errorPage.home}
      </Link>
    </section>
  );
}
