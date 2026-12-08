// Evaluates the saved prototype model (frontend/public/models/prototype) on
// data/test — photos by authors whose photos were NOT used for training.
// Writes EVALUATION.md and evaluation.json.

import "./node-compat.mjs";
import tf from "@tensorflow/tfjs-node";
import { readFile, writeFile } from "node:fs/promises";
import path from "node:path";
import { LABELS, MODEL_DIR, loadImage, loadManifest } from "./common.mjs";

const THRESHOLD = Number(process.env.THRESHOLD ?? 0.7);
const manifest = await loadManifest();
const test = manifest.items.filter((i) => i.split === "test");
const trainCount = manifest.items.filter((i) => i.split === "train").length;

// Load exactly the files the website serves.
const model = await tf.loadLayersModel(`file://${path.join(MODEL_DIR, "model.json")}`);
const meta = JSON.parse(await readFile(path.join(MODEL_DIR, "metadata.json"), "utf8"));
if (JSON.stringify(meta.labels) !== JSON.stringify(LABELS)) throw new Error("label order mismatch");

const results = [];
for (const item of test) {
  const x = await loadImage(item.file);
  const probs = Array.from(tf.tidy(() => model.predict(x.expandDims(0)).dataSync()));
  x.dispose();
  const best = probs.indexOf(Math.max(...probs));
  results.push({
    file: item.file,
    page: item.page,
    title: item.title,
    truth: item.label,
    predicted: LABELS[best],
    confidence: probs[best],
    correct: LABELS[best] === item.label,
    confident: probs[best] >= THRESHOLD,
  });
}

const pct = (n, d) => (d ? `${((100 * n) / d).toFixed(1)}%` : "—");
const correct = results.filter((r) => r.correct).length;
const confident = results.filter((r) => r.confident);
const confidentCorrect = confident.filter((r) => r.correct).length;

const confusion = LABELS.map((t) => LABELS.map((p) => results.filter((r) => r.truth === t && r.predicted === p).length));
const perClass = LABELS.map((l, i) => {
  const total = results.filter((r) => r.truth === l).length;
  const tp = confusion[i][i];
  const predicted = results.filter((r) => r.predicted === l).length;
  const conf = results.filter((r) => r.truth === l && r.confident);
  return {
    label: l,
    total,
    correct: tp,
    recall: total ? tp / total : null,
    precision: predicted ? tp / predicted : null,
    confidentShown: conf.length,
    confidentCorrect: conf.filter((r) => r.correct).length,
  };
});

const summary = {
  evaluatedAt: new Date().toISOString(),
  model: "frontend/public/models/prototype",
  threshold: THRESHOLD,
  trainImages: trainCount,
  testImages: results.length,
  accuracy: correct / results.length,
  confidentShare: confident.length / results.length,
  confidentAccuracy: confident.length ? confidentCorrect / confident.length : null,
  perClass,
  confusion,
  results,
};
await writeFile(path.join(import.meta.dirname, "evaluation.json"), JSON.stringify(summary, null, 2));

const md = [];
md.push("# Оценка прототипной модели сканера");
md.push("");
md.push(`Дата: ${summary.evaluatedAt.slice(0, 10)}. Модель: \`frontend/public/models/prototype/\` (файлы, которые отдаёт сайт).`);
md.push("");
md.push("## Что это за модель");
md.push("");
md.push("- Формат: экспорт Teachable Machine для TensorFlow.js (`model.json` + `weights.bin` + `metadata.json`).");
md.push("- База: та же сеть, что использует Teachable Machine (MobileNetV2 α=0.35, 224 px), голова Dense(100) → Dense(6).");
md.push("- **Обучена скриптом `ml/train.mjs`, а не на сайте Teachable Machine.** Модель, обученная на сайте TM, не проверялась.");
md.push(`- Обучение: ${trainCount} фото с Wikimedia Commons (+ зеркальные копии). Проверка: ${results.length} других фото.`);
md.push("- Тестовые фото сделаны **другими авторами**, чем обучающие (разбиение по автору), и в обучении не участвовали.");
md.push("");
md.push("## Итог");
md.push("");
md.push(`| Показатель | Значение |`);
md.push(`|---|---|`);
md.push(`| Верная категория (top-1), все тестовые фото | ${correct} из ${results.length} — ${pct(correct, results.length)} |`);
md.push(`| Фото с уверенностью ≥ ${THRESHOLD} (сайт показывает категорию) | ${confident.length} из ${results.length} — ${pct(confident.length, results.length)} |`);
md.push(`| Из них верно | ${confidentCorrect} из ${confident.length} — ${pct(confidentCorrect, confident.length)} |`);
md.push(`| Ниже порога (сайт пишет «Не удалось уверенно определить продукт») | ${results.length - confident.length} |`);
md.push("");
md.push("## Как порог уверенности меняет результат");
md.push("");
md.push("| Порог | Сайт показывает категорию | Из них верно | «Не удалось уверенно определить» |");
md.push("|---|---|---|---|");
for (const th of [0.5, 0.6, 0.7, 0.8, 0.9, 0.95]) {
  const shown = results.filter((r) => r.confidence >= th);
  const ok = shown.filter((r) => r.correct).length;
  md.push(`| ${th}${th === THRESHOLD ? " (текущий)" : ""} | ${shown.length} из ${results.length} | ${ok} — ${pct(ok, shown.length)} | ${results.length - shown.length} |`);
}
md.push("");
md.push("Порог выбран заранее (0.7) и по этой таблице не подбирался: она получена на тех же тестовых фото и нужна только для понимания компромисса.");
md.push("");
md.push("## По категориям");
md.push("");
md.push("| Категория | Тест-фото | Верно (top-1) | Полнота | Точность | Показано с уверенностью ≥ порога | Из них верно |");
md.push("|---|---|---|---|---|---|---|");
for (const c of perClass) {
  md.push(
    `| ${c.label} | ${c.total} | ${c.correct} | ${c.recall === null ? "—" : pct(c.correct, c.total)} | ${
      c.precision === null ? "—" : (100 * c.precision).toFixed(1) + "%"
    } | ${c.confidentShown} | ${c.confidentCorrect} |`,
  );
}
md.push("");
md.push("## Матрица ошибок (строка — правильный ответ, столбец — ответ модели)");
md.push("");
md.push(`| | ${LABELS.join(" | ")} |`);
md.push(`|---|${LABELS.map(() => "---").join("|")}|`);
LABELS.forEach((l, i) => md.push(`| **${l}** | ${confusion[i].join(" | ")} |`));
md.push("");
md.push("## Ошибки модели");
md.push("");
md.push("| Фото (Wikimedia Commons) | Правильно | Модель | Уверенность | Сайт покажет |");
md.push("|---|---|---|---|---|");
for (const r of results.filter((r) => !r.correct).sort((a, b) => b.confidence - a.confidence)) {
  md.push(
    `| [${r.title.replace(/^File:/, "").replace(/\|/g, "/")}](${r.page}) | ${r.truth} | ${r.predicted} | ${(100 * r.confidence).toFixed(1)}% | ${
      r.confident ? "**неверную категорию**" : "«не удалось уверенно определить»"
    } |`,
  );
}
md.push("");
md.push("## Ограничения");
md.push("");
md.push("- Фото Commons — это в основном «чистые» снимки продуктов; фото с телефона в классе могут распознаваться хуже.");
md.push("- Класс «soda» собран в основном из бутылок и банок колы; другие газированные напитки модель может не узнать.");
md.push("- Модель определяет только категорию. Состав в карточке — справочные данные одного образца из каталога.");
md.push("- Для защиты проекта лучше обучить модель в Teachable Machine на собственных фото и повторить эту проверку.");
md.push("");
md.push("Полные результаты по каждому фото: `ml/evaluation.json`. Повторить: `cd ml && npm run evaluate`.");
await writeFile(path.join(import.meta.dirname, "EVALUATION.md"), md.join("\n") + "\n");

console.log(`top-1 ${pct(correct, results.length)}; confident ${confident.length}/${results.length}, of them correct ${pct(confidentCorrect, confident.length)}`);
console.table(perClass.map((c) => ({ label: c.label, total: c.total, correct: c.correct, confident: c.confidentShown, confidentCorrect: c.confidentCorrect })));
