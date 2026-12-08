import "server-only";
import { cookies } from "next/headers";
import { getDict, LANG_COOKIE, parseLang } from "./i18n.ts";
import type { Lang } from "./types.ts";

export async function getLang(): Promise<Lang> {
  return parseLang((await cookies()).get(LANG_COOKIE)?.value);
}

export async function getI18n() {
  const lang = await getLang();
  return { lang, t: getDict(lang) };
}
