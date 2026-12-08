"use client";

import Link from "next/link";
import { useCallback, useEffect, useRef, useState } from "react";
import { normalizeLabel } from "@/config/labels";
import { fmtPercent } from "@/lib/format";
import { getDict } from "@/lib/i18n";
import { loadTmModel, predict, type LoadedModel, type Prediction } from "@/lib/tm-model";
import type { Lang } from "@/lib/types";

export interface ScannerCategory {
  slug: string;
  icon: string;
  name: { kk: string; ru: string };
}

interface Props {
  lang: Lang;
  modelUrl: string;
  threshold: number;
  labelToSlug: Record<string, string>;
  /** product slug → its category (for display names and icons). */
  categories: Record<string, ScannerCategory>;
}

const ACCEPTED_TYPES = ["image/jpeg", "image/png", "image/webp", "image/gif", "image/bmp"];
const MAX_BYTES = 20 * 1024 * 1024;

type ModelState = { status: "loading" } | { status: "ready"; model: LoadedModel } | { status: "error"; detail: string };
type CameraState = "off" | "starting" | "on";
type ErrorKey = keyof ReturnType<typeof getDict>["scanner"]["errors"];

export function Scanner({ lang, modelUrl, threshold, labelToSlug, categories }: Props) {
  const t = getDict(lang);
  const s = t.scanner;

  const [model, setModel] = useState<ModelState>({ status: "loading" });
  const [camera, setCamera] = useState<CameraState>("off");
  const [error, setError] = useState<ErrorKey | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [analyzing, setAnalyzing] = useState(false);
  const [predictions, setPredictions] = useState<Prediction[] | null>(null);

  const videoRef = useRef<HTMLVideoElement>(null);
  const streamRef = useRef<MediaStream | null>(null);
  const fileInputRef = useRef<HTMLInputElement>(null);
  const objectUrlRef = useRef<string | null>(null);

  // ---- model -------------------------------------------------------------
  useEffect(() => {
    let cancelled = false;
    loadTmModel(modelUrl)
      .then((m) => {
        if (cancelled) m.model.dispose();
        else setModel({ status: "ready", model: m });
      })
      .catch((e: Error) => {
        if (!cancelled) setModel({ status: "error", detail: e.message });
      });
    return () => {
      cancelled = true;
    };
  }, [modelUrl]);

  const unmappedLabels =
    model.status === "ready" ? model.model.labels.filter((l) => !labelToSlug[normalizeLabel(l)]) : [];

  // ---- camera ------------------------------------------------------------
  const stopCamera = useCallback(() => {
    streamRef.current?.getTracks().forEach((track) => track.stop());
    streamRef.current = null;
    if (videoRef.current) videoRef.current.srcObject = null;
    setCamera("off");
  }, []);

  useEffect(() => {
    // Release the camera when leaving the page or hiding the tab.
    const onHide = () => stopCamera();
    window.addEventListener("pagehide", onHide);
    return () => {
      window.removeEventListener("pagehide", onHide);
      stopCamera();
      if (objectUrlRef.current) URL.revokeObjectURL(objectUrlRef.current);
    };
  }, [stopCamera]);

  async function startCamera() {
    setError(null);
    if (!window.isSecureContext || !navigator.mediaDevices?.getUserMedia) {
      setError("cameraInsecure");
      return;
    }
    setCamera("starting");
    try {
      const stream = await navigator.mediaDevices.getUserMedia({
        video: { facingMode: { ideal: "environment" }, width: { ideal: 1280 }, height: { ideal: 720 } },
        audio: false,
      });
      streamRef.current = stream;
      setCamera("on");
    } catch (e) {
      const name = (e as DOMException).name;
      setCamera("off");
      if (name === "NotAllowedError" || name === "SecurityError") setError("cameraDenied");
      else if (name === "NotFoundError" || name === "OverconstrainedError") setError("cameraNotFound");
      else if (name === "NotReadableError" || name === "AbortError") setError("cameraBusy");
      else setError("cameraOther");
    }
  }

  // Attach the stream once the <video> is rendered.
  useEffect(() => {
    const video = videoRef.current;
    if (camera === "on" && video && streamRef.current && video.srcObject !== streamRef.current) {
      video.srcObject = streamRef.current;
      video.play().catch(() => setError("cameraOther"));
    }
  }, [camera]);

  // ---- classification ----------------------------------------------------
  async function classify(src: HTMLImageElement | HTMLCanvasElement) {
    if (model.status !== "ready") return;
    setAnalyzing(true);
    try {
      setPredictions(await predict(model.model, src));
    } catch {
      setError("predict");
    } finally {
      setAnalyzing(false);
    }
  }

  function setPreviewUrl(url: string | null, isObjectUrl: boolean) {
    if (objectUrlRef.current) URL.revokeObjectURL(objectUrlRef.current);
    objectUrlRef.current = isObjectUrl ? url : null;
    setPreview(url);
  }

  async function onFile(file: File | undefined) {
    if (!file) return;
    stopCamera();
    setError(null);
    setPredictions(null);
    if (!ACCEPTED_TYPES.includes(file.type)) {
      setPreviewUrl(null, false);
      setError("unsupportedFile");
      return;
    }
    if (file.size > MAX_BYTES) {
      setPreviewUrl(null, false);
      setError("tooLarge");
      return;
    }
    const url = URL.createObjectURL(file);
    const img = new Image();
    img.src = url;
    try {
      await img.decode();
    } catch {
      URL.revokeObjectURL(url);
      setPreviewUrl(null, false);
      setError("decodeFailed");
      return;
    }
    setPreviewUrl(url, true);
    await classify(img);
  }

  async function capture() {
    const video = videoRef.current;
    if (!video || !video.videoWidth) return;
    const canvas = document.createElement("canvas");
    canvas.width = video.videoWidth;
    canvas.height = video.videoHeight;
    canvas.getContext("2d")?.drawImage(video, 0, 0);
    stopCamera();
    setError(null);
    setPreviewUrl(canvas.toDataURL("image/jpeg", 0.9), false);
    await classify(canvas);
  }

  // ---- render ------------------------------------------------------------
  const top = predictions?.[0];
  const topSlug = top ? labelToSlug[normalizeLabel(top.label)] : undefined;
  const confident = !!top && !!topSlug && top.probability >= threshold;
  const nameOf = (label: string) => {
    const slug = labelToSlug[normalizeLabel(label)];
    const c = slug ? categories[slug] : undefined;
    return c ? `${c.icon} ${c.name[lang]}` : label;
  };
  const isPrototype = model.status === "ready" && model.model.metadata.userMetadata?.foodcheckPrototype === true;
  const modelReady = model.status === "ready";

  return (
    <div className="scanner">
      <div className="scanner-status" data-testid="model-status" data-status={model.status}>
        {model.status === "loading" && <span className="pill">⏳ {s.modelLoading}</span>}
        {model.status === "ready" && <span className="pill pill-ok">✅ {s.modelReady}</span>}
        <span className="pill">{s.threshold(fmtPercent(threshold, lang))}</span>
      </div>

      {model.status === "error" && (
        <div className="alert alert-error" role="alert" data-testid="model-error">
          <strong>{s.errors.modelLoad}</strong>
          <code className="small">{model.detail}</code>
          <Link href="/scanner/setup" className="btn btn-secondary">
            🛠️ {s.setupLink}
          </Link>
        </div>
      )}
      {unmappedLabels.length > 0 && (
        <div className="alert alert-error" role="alert">
          {s.errors.modelLabels} <code>{unmappedLabels.join(", ")}</code>{" "}
          <Link href="/scanner/setup">{s.setupLink}</Link>
        </div>
      )}
      {isPrototype && (
        <div className="note" data-testid="prototype-note">
          <strong>🧪 {s.prototypeTitle}.</strong> {s.prototypeText} <Link href="/scanner/setup">{s.setupLink}</Link>
        </div>
      )}

      <div className="scanner-controls">
        <input
          ref={fileInputRef}
          type="file"
          accept="image/jpeg,image/png,image/webp,image/gif,image/bmp"
          className="visually-hidden"
          id="photo-input"
          data-testid="file-input"
          onChange={(e) => {
            void onFile(e.target.files?.[0]);
            e.target.value = "";
          }}
          disabled={!modelReady}
        />
        <label htmlFor="photo-input" className={modelReady ? "btn btn-primary btn-lg" : "btn btn-primary btn-lg disabled"} aria-disabled={!modelReady}>
          🖼️ {s.upload}
        </label>
        {camera === "off" ? (
          <button type="button" className="btn btn-secondary btn-lg" onClick={startCamera} disabled={!modelReady} data-testid="camera-on">
            📷 {s.cameraOn}
          </button>
        ) : (
          <button type="button" className="btn btn-ghost btn-lg" onClick={stopCamera} data-testid="camera-off">
            ✖️ {s.cameraOff}
          </button>
        )}
      </div>

      {error && (
        <div className="alert alert-error" role="alert" data-testid="scanner-error" data-error={error}>
          {s.errors[error]}
        </div>
      )}

      {camera !== "off" && (
        <div className="camera-box">
          {camera === "starting" && <p className="muted">{s.cameraStarting}</p>}
          <video ref={videoRef} playsInline muted className="camera-video" data-testid="camera-video" />
          {camera === "on" && (
            <button type="button" className="btn btn-primary btn-xl capture-btn" onClick={capture} data-testid="capture">
              📸 {s.capture}
            </button>
          )}
        </div>
      )}

      {(preview || analyzing || predictions) && (
        <div className="scanner-result">
          {preview && (
            <figure className="preview">
              {/* eslint-disable-next-line @next/next/no-img-element -- local object/data URL */}
              <img src={preview} alt={s.preview} data-testid="preview" />
            </figure>
          )}
          <div className="result-panel" aria-live="polite">
            <h2>{s.resultTitle}</h2>
            {analyzing && <p>⏳ {s.analyzing}</p>}
            {top && !analyzing && (
              <div data-testid="result" data-label={top.label} data-confident={confident ? "yes" : "no"}>
                <div className="result-top">
                  <span className="muted">{s.topCategory}</span>
                  <strong className="result-label">{nameOf(top.label)}</strong>
                  <span className="muted">
                    {s.confidence}: <b data-testid="confidence">{fmtPercent(top.probability, lang)}</b>
                  </span>
                </div>
                {confident ? (
                  <Link href={`/products/${topSlug}`} className="btn btn-primary btn-lg" data-testid="open-card">
                    {s.openCard(categories[topSlug!]?.name[lang] ?? top.label)} →
                  </Link>
                ) : (
                  <div className="alert alert-warn" data-testid="low-confidence">
                    <strong>{s.lowConfidence}</strong>
                    <span>{s.lowHint}</span>
                  </div>
                )}
                <details className="all-scores">
                  <summary>{s.allScores}</summary>
                  <ul>
                    {predictions!.map((p) => (
                      <li key={p.label}>
                        <span>{nameOf(p.label)}</span>
                        <span className="bar-track">
                          <span className="bar-fill" style={{ width: `${p.probability * 100}%` }} />
                        </span>
                        <span>{fmtPercent(p.probability, lang)}</span>
                      </li>
                    ))}
                  </ul>
                </details>
              </div>
            )}
          </div>
        </div>
      )}
    </div>
  );
}
