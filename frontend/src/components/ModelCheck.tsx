"use client";

import { useEffect, useState } from "react";
import { normalizeLabel } from "@/config/labels";
import { getDict } from "@/lib/i18n";
import { loadTmModel } from "@/lib/tm-model";
import type { Lang } from "@/lib/types";

type FileCheck = { name: string; ok: boolean; detail?: string };
interface Report {
  files: FileCheck[];
  labels: string[] | null;
  load: { ok: boolean; detail?: string } | null;
  prototype: boolean;
}

async function check(modelUrl: string): Promise<Report> {
  const files: FileCheck[] = [];
  let labels: string[] | null = null;
  let prototype = false;

  let weightPaths: string[] = [];
  try {
    const res = await fetch(`${modelUrl}model.json`, { cache: "no-cache" });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const json = (await res.json()) as { modelTopology?: unknown; weightsManifest?: { paths: string[] }[] };
    if (!json.modelTopology || !json.weightsManifest) throw new Error("not a TensorFlow.js layers model");
    weightPaths = json.weightsManifest.flatMap((g) => g.paths);
    files.push({ name: "model.json", ok: true });
  } catch (e) {
    files.push({ name: "model.json", ok: false, detail: (e as Error).message });
  }
  for (const p of weightPaths) {
    try {
      const res = await fetch(`${modelUrl}${p}`, { method: "HEAD", cache: "no-cache" });
      files.push({ name: p, ok: res.ok, detail: res.ok ? undefined : `HTTP ${res.status}` });
    } catch (e) {
      files.push({ name: p, ok: false, detail: (e as Error).message });
    }
  }
  try {
    const res = await fetch(`${modelUrl}metadata.json`, { cache: "no-cache" });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const meta = (await res.json()) as { labels?: string[]; userMetadata?: { foodcheckPrototype?: boolean } };
    if (!Array.isArray(meta.labels)) throw new Error("no labels");
    labels = meta.labels;
    prototype = meta.userMetadata?.foodcheckPrototype === true;
    files.push({ name: "metadata.json", ok: true });
  } catch (e) {
    files.push({ name: "metadata.json", ok: false, detail: (e as Error).message });
  }

  let load: Report["load"] = null;
  if (files.every((f) => f.ok)) {
    try {
      const m = await loadTmModel(modelUrl);
      m.model.dispose();
      load = { ok: true };
    } catch (e) {
      load = { ok: false, detail: (e as Error).message };
    }
  }
  return { files, labels, load, prototype };
}

export function ModelCheck({ lang, modelUrl, threshold, labelToSlug }: { lang: Lang; modelUrl: string; threshold: number; labelToSlug: Record<string, string> }) {
  const t = getDict(lang).setup;
  const [report, setReport] = useState<Report | null>(null);

  useEffect(() => {
    check(modelUrl).then(setReport);
  }, [modelUrl]);

  const modelLabels = new Set((report?.labels ?? []).map(normalizeLabel));
  const expected = Object.keys(labelToSlug);
  const extra = (report?.labels ?? []).filter((l) => !labelToSlug[normalizeLabel(l)]);
  const labelsOk = !!report?.labels && extra.length === 0 && expected.every((k) => modelLabels.has(k));
  const allOk = !!report && report.files.every((f) => f.ok) && labelsOk && report.load?.ok === true;

  return (
    <section className="panel" data-testid="model-check" data-ready={report ? (allOk ? "yes" : "no") : "pending"}>
      <h2>{t.statusTitle}</h2>
      <dl className="source-list">
        <div>
          <dt>{t.configuredUrl}</dt>
          <dd>
            <code>{modelUrl}</code>
          </dd>
        </div>
        <div>
          <dt>{t.thresholdLabel}</dt>
          <dd>
            <code>{threshold}</code>
          </dd>
        </div>
      </dl>

      {!report && <p>⏳ {t.checking}</p>}
      {report && (
        <>
          <ul className="check-list">
            {report.files.map((f) => (
              <li key={f.name} className={f.ok ? "ok" : "fail"}>
                {f.ok ? "✅" : "❌"} <code>{f.name}</code> — {f.ok ? t.fileOk : `${t.fileMissing}${f.detail ? ` (${f.detail})` : ""}`}
              </li>
            ))}
            {report.load && (
              <li className={report.load.ok ? "ok" : "fail"}>
                {report.load.ok ? "✅" : "❌"} {t.loadTest} — {report.load.ok ? t.loadOk : `${t.loadFail}: ${report.load.detail}`}
              </li>
            )}
          </ul>

          <h3>{t.labelsTitle}</h3>
          <table className="table">
            <thead>
              <tr>
                <th>{t.label}</th>
                <th>{t.slug}</th>
                <th />
              </tr>
            </thead>
            <tbody>
              {expected.map((label) => (
                <tr key={label}>
                  <td>
                    <code>{label}</code>
                  </td>
                  <td>
                    <code>{labelToSlug[label]}</code>
                  </td>
                  <td>{modelLabels.has(label) ? `✅ ${t.mapped}` : `❌ ${t.missingInModel}`}</td>
                </tr>
              ))}
              {extra.map((label) => (
                <tr key={label}>
                  <td>
                    <code>{label}</code>
                  </td>
                  <td>—</td>
                  <td>❌ {t.unmapped}</td>
                </tr>
              ))}
            </tbody>
          </table>

          <p className={allOk ? "note note-ok" : "note note-warn"} data-testid="model-check-summary">
            {allOk ? `✅ ${t.allGood}` : `⚠️ ${t.notReady}`}
          </p>
        </>
      )}
    </section>
  );
}
