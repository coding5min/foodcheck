import type { Metadata, Viewport } from "next";
import Link from "next/link";
import { LangSwitch } from "@/components/LangSwitch";
import { NavLinks } from "@/components/NavLinks";
import { getI18n } from "@/lib/lang-server";
import "./globals.css";

export const metadata: Metadata = {
  title: { default: "FoodCheck AI", template: "%s · FoodCheck AI" },
  description: "Тағамды таны, құрамын біл, дұрыс таңдау жаса!",
  icons: { icon: "/favicon.svg" },
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  themeColor: "#16a34a",
};

export default async function RootLayout({ children }: { children: React.ReactNode }) {
  const { lang, t } = await getI18n();
  return (
    <html lang={lang}>
      <body>
        <header className="site-header">
          <div className="container header-inner">
            <Link href="/" className="brand" aria-label="FoodCheck AI">
              <span className="brand-icon" aria-hidden="true">🥗</span>
              <span>FoodCheck <b>AI</b></span>
            </Link>
            <NavLinks
              items={[
                { href: "/", label: t.nav.home, icon: "🏠" },
                { href: "/products", label: t.nav.products, icon: "📋" },
                { href: "/compare", label: t.nav.compare, icon: "⚖️" },
                { href: "/scanner", label: t.nav.scanner, icon: "📷" },
              ]}
            />
            <LangSwitch lang={lang} label={t.switchTo} short={t.switchToShort} />
          </div>
        </header>
        <main className="container main">{children}</main>
        <footer className="site-footer">
          <div className="container">{t.footer}</div>
        </footer>
      </body>
    </html>
  );
}
