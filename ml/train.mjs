// Trains a Teachable-Machine-format image model (TensorFlow.js) on data/train.
// Architecture and hyper-parameters follow @teachablemachine/image v2:
//   base   = MobileNetV2 α=0.35, 224 px, truncated at "out_relu" + GlobalAveragePooling2D
//   head   = Dense(100, relu) → Dense(classes, softmax, no bias), Adam(0.001), 50 epochs, batch 16
//   export = sequential(base, head) → model.json + weights.bin + metadata.json
// Output goes to frontend/public/models/prototype/.

import "./node-compat.mjs";
import tf from "@tensorflow/tfjs-node";
import { createHash } from "node:crypto";
import { mkdir, writeFile } from "node:fs/promises";
import path from "node:path";
import { IMAGE_SIZE, LABELS, MODEL_DIR, TM_BASE_URL, loadImage, loadManifest } from "./common.mjs";

tf.setBackend("tensorflow");
const manifest = await loadManifest();
// Deterministic shuffle: validationSplit takes the LAST 15 % of samples, so the
// classes must be mixed (each photo and its mirror stay next to each other).
const key = (s) => createHash("sha1").update(s).digest("hex");
const train = manifest.items.filter((i) => i.split === "train").sort((a, b) => key(a.file).localeCompare(key(b.file)));
console.log(`train images: ${train.length}`);

console.log("loading Teachable Machine base network…");
const mobilenet = await tf.loadLayersModel(TM_BASE_URL);
const truncated = tf.model({ inputs: mobilenet.inputs, outputs: mobilenet.getLayer("out_relu").output });
const base = tf.sequential();
base.add(truncated);
base.add(tf.layers.globalAveragePooling2d({}));

// Embeddings for every image and its horizontal mirror (simple augmentation).
const xs = [];
const ys = [];
for (const [n, item] of train.entries()) {
  for (const flip of [false, true]) {
    let img;
    try {
      img = await loadImage(item.file, { flip });
    } catch (e) {
      console.warn(`skip ${item.file}: ${e.message}`);
      break;
    }
    const emb = tf.tidy(() => base.predict(img.expandDims(0)).squeeze());
    img.dispose();
    xs.push(emb);
    ys.push(LABELS.indexOf(item.label));
  }
  if (n % 50 === 0) console.log(`  embedded ${n}/${train.length}`);
}
const X = tf.stack(xs);
xs.forEach((t) => t.dispose());
const Y = tf.oneHot(tf.tensor1d(ys, "int32"), LABELS.length).toFloat();

// Balanced class weights (classes have different photo counts).
const counts = LABELS.map((_, i) => ys.filter((y) => y === i).length);
const classWeight = Object.fromEntries(counts.map((c, i) => [i, ys.length / (LABELS.length * Math.max(c, 1))]));
console.log("per-class samples (with mirrors):", Object.fromEntries(LABELS.map((l, i) => [l, counts[i]])));

tf.setBackend("tensorflow");
const seedInit = (seed) => tf.initializers.varianceScaling({ scale: 1, mode: "fanIn", distribution: "uniform", seed });
const head = tf.sequential({
  layers: [
    tf.layers.dense({ inputShape: [X.shape[1]], units: 100, activation: "relu", kernelInitializer: seedInit(42), useBias: true }),
    tf.layers.dense({ units: LABELS.length, activation: "softmax", kernelInitializer: seedInit(43), useBias: false }),
  ],
});
head.compile({ optimizer: tf.train.adam(0.001), loss: "categoricalCrossentropy", metrics: ["accuracy"] });
const history = await head.fit(X, Y, {
  epochs: 50,
  batchSize: 16,
  shuffle: true,
  validationSplit: 0.15,
  classWeight,
  verbose: 0,
  callbacks: {
    onEpochEnd: (epoch, logs) => {
      if ((epoch + 1) % 10 === 0)
        console.log(`  epoch ${epoch + 1}: loss ${logs.loss.toFixed(3)} acc ${logs.acc.toFixed(3)} val_acc ${logs.val_acc.toFixed(3)}`);
    },
  },
});

// Final model exactly like Teachable Machine's export: sequential(base, head).
const full = tf.sequential();
full.add(base);
full.add(head);
await mkdir(MODEL_DIR, { recursive: true });
await full.save(`file://${MODEL_DIR}`);

const last = history.history;
const metadata = {
  tfjsVersion: tf.version.tfjs,
  packageName: "foodcheck-ml-prototype",
  packageVersion: "0.1.0",
  timeStamp: new Date().toISOString(),
  modelName: "foodcheck-prototype",
  labels: LABELS,
  imageSize: IMAGE_SIZE,
  userMetadata: {
    foodcheckPrototype: true,
    format: "Teachable Machine image model (TensorFlow.js layers): model.json + weights.bin + metadata.json",
    base: TM_BASE_URL,
    trainedWith: "ml/train.mjs (not the Teachable Machine website)",
    trainingData: "Wikimedia Commons, see ml/data/manifest.json and ml/CREDITS.md",
    trainImages: train.length,
    finalTrainAccuracy: Number(last.acc.at(-1).toFixed(4)),
    finalValidationAccuracy: Number(last.val_acc.at(-1).toFixed(4)),
  },
};
await writeFile(path.join(MODEL_DIR, "metadata.json"), JSON.stringify(metadata, null, 2));
console.log(`saved to ${MODEL_DIR}`);
