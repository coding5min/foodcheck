"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";

interface Item {
  href: string;
  label: string;
  icon: string;
}

export function NavLinks({ items }: { items: Item[] }) {
  const pathname = usePathname();
  return (
    <nav className="nav" aria-label="main">
      {items.map((it) => {
        const active = it.href === "/" ? pathname === "/" : pathname.startsWith(it.href);
        return (
          <Link key={it.href} href={it.href} className={active ? "nav-link active" : "nav-link"} aria-current={active ? "page" : undefined}>
            <span aria-hidden="true">{it.icon}</span> {it.label}
          </Link>
        );
      })}
    </nav>
  );
}
