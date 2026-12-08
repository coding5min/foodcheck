// Writes CREDITS.md (author and licence of every photo used) from data/manifest.json.
import { writeFile } from "node:fs/promises";
import path from "node:path";
import { loadManifest } from "./common.mjs";

const m = await loadManifest();
const lines = [
  "# Фото для прототипной модели — авторы и лицензии",
  "",
  `Источник: Wikimedia Commons. Собрано скриптом \`ml/collect.mjs\` (${m.createdAt.slice(0, 10)}).`,
  "Фото использовались для обучения/проверки прототипной модели и в репозиторий не входят.",
  "",
  "| Набор | Класс | Файл Commons | Автор | Лицензия |",
  "|---|---|---|---|---|",
];
for (const i of [...m.items].sort((a, b) => (a.split + a.label + a.title).localeCompare(b.split + b.label + b.title))) {
  const cell = (s) => String(s).replace(/\|/g, "/").slice(0, 80);
  lines.push(`| ${i.split} | ${i.label} | [${cell(i.title.replace(/^File:/, ""))}](${i.page}) | ${cell(i.artist)} | ${cell(i.license)} |`);
}
await writeFile(path.join(import.meta.dirname, "CREDITS.md"), lines.join("\n") + "\n");
console.log(`CREDITS.md: ${m.items.length} photos`);
