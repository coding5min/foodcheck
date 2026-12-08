# Прототип модели сканера (формат Teachable Machine)

Здесь собирается **прототипная** модель для страницы `/scanner`, чтобы сканер можно было
проверить до того, как появится модель, обученная в Teachable Machine на собственных фото проекта.

- Формат — как у экспорта Teachable Machine для TensorFlow.js: `model.json` + `weights.bin` +
  `metadata.json` (с полем `labels`). Сайт загружает его тем же кодом, что и настоящий экспорт.
- Базовая сеть — та же, что скачивает Teachable Machine (MobileNetV2 α=0.35, 224 px),
  голова Dense(100, relu) → Dense(6, softmax), Adam 0.001, 50 эпох, батч 16, предобработка `/127 − 1`.
- **Модель обучена скриптом, а не на сайте Teachable Machine.** Совместимость с настоящим
  экспортом TM проверена по формату файлов и коду загрузки, но сам экспорт из TM не проверялся.
- Фото — Wikimedia Commons (открытые лицензии), по 100 на класс. Тестовые фото сделаны
  другими авторами, чем обучающие. Авторы и лицензии — в [CREDITS.md](CREDITS.md).
- Результаты проверки — в [EVALUATION.md](EVALUATION.md).

## Повторить

Нужен Node.js ≥ 22 и доступ в интернет.

```bash
cd ml
npm install
npm approve-scripts @tensorflow/tfjs-node && npm rebuild @tensorflow/tfjs-node  # npm ≥ 11 блокирует install-скрипт, скачивающий libtensorflow
npm run collect    # ~600 фото → data/train, data/test, data/manifest.json (10–20 минут)
npm run train      # → ../frontend/public/models/prototype/
npm run evaluate   # → EVALUATION.md, evaluation.json
npm run credits    # → CREDITS.md
```

`node-compat.mjs` добавляет `util.isNullOrUndefined`, который tfjs-node 4.22 ещё вызывает,
а в Node.js 23+ его уже нет.

## Классы и каталог

| Метка модели | Карточка образца (slug) |
|---|---|
| `chips` | `lays-chips-nature` |
| `chocolate` | `milka-alpine-milk` |
| `soda` | `coca-cola-original` |
| `apple` | `apple-raw-usda` |
| `banana` | `banana-raw-usda` |
| `yogurt` | `yogurt-plain-whole-milk-usda` |

Соответствие задано в `frontend/src/config/labels.ts`.
