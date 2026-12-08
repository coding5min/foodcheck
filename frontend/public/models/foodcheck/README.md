# Модель Teachable Machine проекта

Положите сюда файлы экспорта Teachable Machine (Export Model → Tensorflow.js → Download):

- `model.json`
- `metadata.json`
- `weights.bin`

Классы модели должны называться `chips`, `chocolate`, `soda`, `apple`, `banana`, `yogurt`
(см. `frontend/src/config/labels.ts`). Затем задайте `SCANNER_MODEL_URL=/models/foodcheck/`
в `.env` и пересоберите: `docker compose up --build`. Проверка: страница `/scanner/setup`.
