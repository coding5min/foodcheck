// Browser-only loader for a Teachable Machine image model exported for
// TensorFlow.js ("Export Model → Tensorflow.js → Download": model.json,
// metadata.json, weights.bin). Preprocessing matches @teachablemachine/image:
// centre square crop, resize to metadata.imageSize, pixels / 127 − 1.

import type * as tfType from "@tensorflow/tfjs";

export interface TmMetadata {
  labels: string[];
  imageSize?: number;
  modelName?: string;
  tmVersion?: string;
  timeStamp?: string;
  userMetadata?: { foodcheckPrototype?: boolean; [k: string]: unknown };
}

export interface LoadedModel {
  tf: typeof tfType;
  model: tfType.LayersModel;
  metadata: TmMetadata;
  labels: string[];
  imageSize: number;
}

export class ModelLoadError extends Error {}

export async function loadTmModel(modelUrl: string): Promise<LoadedModel> {
  let tf: typeof tfType;
  try {
    tf = await import("@tensorflow/tfjs");
    await tf.ready();
  } catch (e) {
    throw new ModelLoadError(`TensorFlow.js: ${(e as Error).message}`);
  }

  let metadata: TmMetadata;
  try {
    const res = await fetch(`${modelUrl}metadata.json`, { cache: "no-cache" });
    if (!res.ok) throw new Error(`metadata.json: HTTP ${res.status}`);
    metadata = (await res.json()) as TmMetadata;
    if (!Array.isArray(metadata.labels) || metadata.labels.length === 0) throw new Error("metadata.json: no labels");
  } catch (e) {
    throw new ModelLoadError((e as Error).message);
  }

  let model: tfType.LayersModel;
  try {
    model = await tf.loadLayersModel(`${modelUrl}model.json`);
  } catch (e) {
    throw new ModelLoadError(`model.json: ${(e as Error).message}`);
  }

  const out = model.outputs[0]?.shape;
  const classes = out ? out[out.length - 1] : null;
  if (classes !== metadata.labels.length) {
    model.dispose();
    throw new ModelLoadError(`model has ${classes} outputs, metadata has ${metadata.labels.length} labels`);
  }

  const imageSize = metadata.imageSize ?? 224;
  // Warm-up so the first real prediction is fast.
  tf.tidy(() => {
    model.predict(tf.zeros([1, imageSize, imageSize, 3]));
  });
  return { tf, model, metadata, labels: metadata.labels, imageSize };
}

type Drawable = HTMLImageElement | HTMLVideoElement | HTMLCanvasElement | ImageBitmap;

function sourceSize(src: Drawable): [number, number] {
  if (src instanceof HTMLVideoElement) return [src.videoWidth, src.videoHeight];
  if (src instanceof HTMLImageElement) return [src.naturalWidth, src.naturalHeight];
  return [src.width, src.height];
}

/** Centre-crops to a square and scales to size×size, like Teachable Machine. */
export function cropToSquare(src: Drawable, size: number): HTMLCanvasElement {
  const [w, h] = sourceSize(src);
  const side = Math.min(w, h);
  const canvas = document.createElement("canvas");
  canvas.width = size;
  canvas.height = size;
  const ctx = canvas.getContext("2d");
  if (!ctx) throw new Error("2D canvas is not available");
  ctx.drawImage(src, (w - side) / 2, (h - side) / 2, side, side, 0, 0, size, size);
  return canvas;
}

export interface Prediction {
  label: string;
  probability: number;
}

/** Returns all classes sorted by probability, highest first. */
export async function predict(m: LoadedModel, src: Drawable): Promise<Prediction[]> {
  const canvas = cropToSquare(src, m.imageSize);
  const { tf } = m;
  const output = tf.tidy(() => {
    const x = tf.browser.fromPixels(canvas).toFloat().div(tf.scalar(127)).sub(tf.scalar(1)).expandDims(0);
    return m.model.predict(x) as tfType.Tensor;
  });
  const probs = Array.from(await output.data());
  output.dispose();
  return m.labels
    .map((label, i) => ({ label, probability: probs[i] ?? 0 }))
    .sort((p, q) => q.probability - p.probability);
}
