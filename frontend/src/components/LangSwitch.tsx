"use client";

import { useRouter } from "next/navigation";
import { useTransition } from "react";
import type { Lang } from "@/lib/types";

export function LangSwitch({ lang, label, short }: { lang: Lang; label: string; short: string }) {
  const router = useRouter();
  const [pending, startTransition] = useTransition();
  const next: Lang = lang === "kk" ? "ru" : "kk";

  function toggle() {
    document.cookie = `lang=${next}; path=/; max-age=31536000; samesite=lax`;
    document.documentElement.lang = next;
    startTransition(() => router.refresh());
  }

  return (
    <button type="button" className="lang-switch" onClick={toggle} disabled={pending} aria-label={label} title={label} data-testid="lang-switch">
      <span aria-hidden="true">🌐</span> {short}
    </button>
  );
}
