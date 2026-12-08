// Scanner configuration.
//
// SCANNER_MODEL_URL and SCANNER_CONFIDENCE_THRESHOLD are read on the server at
// request time (not baked into the build), so they can be changed in .env /
// Compose without rebuilding the image.

import { LABEL_TO_SLUG } from "./labels.ts";

export { LABEL_TO_SLUG, normalizeLabel } from "./labels.ts";

export const DEFAULT_MODEL_URL = "/models/prototype/";
export const DEFAULT_THRESHOLD = 0.7;

export interface ScannerConfig {
  /** Folder that contains model.json, metadata.json and weights*.bin; ends with "/". */
  modelUrl: string;
  /** Minimum top-class probability (0–1) to accept a prediction. */
  threshold: number;
  labelToSlug: Record<string, string>;
}

export function getScannerConfig(): ScannerConfig {
  let modelUrl = process.env.SCANNER_MODEL_URL?.trim() || DEFAULT_MODEL_URL;
  if (!modelUrl.endsWith("/")) modelUrl += "/";
  const raw = Number(process.env.SCANNER_CONFIDENCE_THRESHOLD);
  const threshold = Number.isFinite(raw) && raw > 0 && raw <= 1 ? raw : DEFAULT_THRESHOLD;
  return { modelUrl, threshold, labelToSlug: { ...LABEL_TO_SLUG } };
}
