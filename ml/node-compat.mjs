// @tensorflow/tfjs-node 4.22 still calls util.isNullOrUndefined / util.isArray,
// which were removed in Node.js 23+. Import this module before tfjs-node.
import util from "node:util";

util.isNullOrUndefined ??= (v) => v === null || v === undefined;
util.isArray ??= Array.isArray;
