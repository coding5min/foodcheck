// Builds test fixtures for test/model_test.dart from the web prototype model:
// for a few held-out photos it writes the 224×224 centre crop as PNG (lossless,
// so Dart sees exactly the same pixels) and the tfjs-node probabilities for
// that PNG. Run from flutter/: node tool/make_model_fixtures.mjs
// Needs ml/node_modules (cd ../ml && npm ci, see ml/README.md).
import "../../ml/node-compat.mjs";
import { createRequire } from "node:module";
import { readFile, writeFile } from "node:fs/promises";
import path from "node:path";

const require = createRequire(new URL("../../ml/package.json", import.meta.url));
const tf = require("@tensorflow/tfjs-node");

const ML = path.resolve(import.meta.dirname, "../../ml");
const MODEL = path.resolve(import.meta.dirname, "../assets/model/model.json");
const OUT = path.resolve(import.meta.dirname, "../test/fixtures");
const FILES = [
  "test/apple/" , "test/banana/", "test/chocolate/", "test/soda/",
];

const evalResults = JSON.parse(await readFile(path.join(ML, "evaluation.json"), "utf8")).results;
const model = await tf.loadLayersModel(`file://${MODEL}`);
const labels = JSON.parse(await readFile(path.resolve(path.dirname(MODEL), "metadata.json"), "utf8")).labels;

const expected = [];
for (const prefix of FILES) {
  const item = evalResults.find((r) => r.file.startsWith(prefix));
  const buf = await readFile(path.join(ML, "data", item.file));
  const crop = tf.tidy(() => {
    const img = tf.node.decodeImage(buf, 3, "int32", false);
    const [h, w] = img.shape;
    const side = Math.min(h, w);
    const sq = img.slice([Math.floor((h - side) / 2), Math.floor((w - side) / 2), 0], [side, side, 3]);
    return tf.image.resizeBilinear(sq.toFloat(), [224, 224], true).round().clipByValue(0, 255).toInt();
  });
  const png = await tf.node.encodePng(crop);
  const name = `${item.truth}.png`;
  await writeFile(path.join(OUT, name), png);
  const probs = tf.tidy(() => {
    const x = tf.node.decodeImage(png, 3, "int32", false).toFloat().div(127).sub(1).expandDims(0);
    return model.predict(x).dataSync();
  });
  expected.push({ file: name, source: item.page, probabilities: Object.fromEntries(labels.map((l, i) => [l, probs[i]])) });
  crop.dispose();
}
await writeFile(path.join(OUT, "expected.json"), JSON.stringify({ model: "assets/model (prototype)", runtime: `tfjs-node ${tf.version.tfjs}`, expected }, null, 2) + "\n");
console.log(expected.map((e) => `${e.file}: ${JSON.stringify(e.probabilities)}`).join("\n"));
