import "server-only";
import type { Product } from "./types";

// Server-side calls go straight to the Go service inside the Docker network.
// Browsers reach the same API through Caddy at /api/v1/*.
const API_BASE = (process.env.API_INTERNAL_URL ?? "http://localhost:8080").replace(/\/$/, "");

export class ApiError extends Error {}

async function apiGet(path: string): Promise<Response> {
  let res: Response;
  try {
    res = await fetch(`${API_BASE}/api/v1${path}`, { cache: "no-store", signal: AbortSignal.timeout(5000) });
  } catch (e) {
    throw new ApiError(`API unreachable: ${(e as Error).message}`);
  }
  return res;
}

export async function listProducts(): Promise<Product[]> {
  const res = await apiGet("/products");
  if (!res.ok) throw new ApiError(`GET /products: ${res.status}`);
  const body = (await res.json()) as { products: Product[] };
  return body.products;
}

/** Returns null for an unknown slug. */
export async function getProduct(slug: string): Promise<Product | null> {
  const res = await apiGet(`/products/${encodeURIComponent(slug)}`);
  if (res.status === 404) return null;
  if (!res.ok) throw new ApiError(`GET /products/${slug}: ${res.status}`);
  return (await res.json()) as Product;
}
