import type { Dict } from "@/lib/i18n";
import { fmtPer } from "@/lib/format";
import type { Basis, Lang } from "@/lib/types";

export function BasisBadge({ basis, lang, t }: { basis: Basis; lang: Lang; t: Dict }) {
  return (
    <span className={basis.unit === "ml" ? "basis-badge basis-ml" : "basis-badge"} data-testid="basis">
      {fmtPer(basis, lang, t)}
    </span>
  );
}
