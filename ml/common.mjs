import "./node-compat.mjs";
import tf from "@tensorflow/tfjs-node";
import { readFile } from "node:fs/promises";
import path from "node:path";

export const LABELS = ["chips", "chocolate", "soda", "apple", "banana", "yogurt"];
export const IMAGE_SIZE = 224;
export const DATA = path.resolve(import.meta.dirname, "data");
export const MODEL_DIR = path.resolve(import.meta.dirname, "../frontend/public/models/prototype");
// Same base network Teachable Machine (image, v2) downloads in the browser.
export const TM_BASE_URL =
  "https://storage.googleapis.com/teachable-machine-models/mobilenet_v2_weights_tf_dim_ordering_tf_kernels_0.35_224_no_top/model.json";

export async function loadManifest() {
  return JSON.parse(await readFile(path.join(DATA, "manifest.json"), "utf8"));
}

/**
 * Same preprocessing as @teachablemachine/image: centre square crop, resize to
 * 224×224, pixels / 127 − 1. Returns [224, 224, 3] float tensor.
 */
export async function loadImage(file, { flip = false } = {}) {
  const buf = await readFile(path.join(DATA, file));
  return tf.tidy(() => {
    let img = tf.node.decodeImage(buf, 3, "int32", false);
    const [h, w] = img.shape;
    const side = Math.min(h, w);
    img = img.slice([Math.floor((h - side) / 2), Math.floor((w - side) / 2), 0], [side, side, 3]);
    let x = tf.image.resizeBilinear(img.toFloat(), [IMAGE_SIZE, IMAGE_SIZE], true);
    if (flip) x = tf.reverse(x, 1);
    return x.div(127).sub(1);
  });
}
