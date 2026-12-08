# FoodCheck AI

**«Тағамды таны, құрамын біл, дұрыс таңдау жаса!»**

Адаптивный сайт для школьного научного проекта Ералы. Дети могут изучать состав продуктов
(сахар, соль, жиры, энергия), сравнивать два продукта по измеримым показателям и пробовать
распознавать еду по фото. Основной язык — казахский, есть переключение на русский.
Сайт публичный, без регистрации.

| Страница | Что делает |
|---|---|
| `/` | Название, слоган, описание проекта, кнопка «Бастау» → каталог |
| `/products` | 6 категорий, в каждой конкретный образец с источником данных |
| `/products/:slug` | Карточка образца: показатели, основа измерения, источник, переход к сравнению |
| `/compare` | Два разных продукта рядом, разница и полосы со своей шкалой у каждого показателя |
| `/scanner` | Распознавание категории по фото или кадру камеры (TensorFlow.js, в браузере) |
| `/scanner/setup` | Проверка файлов модели и инструкция по подключению модели Teachable Machine |

## Структура

```
backend/               Go 1.25 · Gin · pgx · PostgreSQL 17
  cmd/server/          точка входа (миграции → seed → HTTP), флаг -healthcheck для Docker
  internal/catalog/    HTTP handler → service → repository (+ тесты)
  internal/database/   встроенные SQL-миграции и идемпотентный seed каталога
  internal/integration/ интеграционный тест на настоящем PostgreSQL
frontend/              Next.js 16 (App Router) · TypeScript · CSS
  src/app/             страницы
  src/config/          путь к модели, порог, соответствие меток модели и slug
  public/models/       prototype/ — прототип модели; foodcheck/ — место для экспорта TM
ml/                    сбор фото, обучение и оценка прототипной модели (см. ml/README.md)
e2e/                   браузерный smoke-тест работающего стека (Chrome + playwright-core)
data/sources/          снимки исходных записей пищевой ценности (USDA, Open Food Facts)
deployment/            Caddyfile, compose.yml для VPS, инструкция (deployment/README.md)
.github/workflows/     ci.yml (pull request), publish.yml (push в main → GHCR)
compose.yml            локальный запуск
```

## Быстрый запуск

Нужен Docker с Compose v2.

```bash
cp .env.example .env    # необязательно: у всех переменных есть значения по умолчанию
docker compose up --build
```

Откройте <http://localhost:8080>. Если порт 8080 занят, задайте другой в `.env`:
`LOCAL_PORT=18091`.

Локально запускается та же схема, что и на сервере: Caddy направляет `/api/v1/*` в Go,
всё остальное — в Next.js; PostgreSQL доступен только внутри Docker-сети, данные хранятся
в именованном томе `pgdata`. При каждом старте backend применяет новые миграции и выполняет
seed каталога (`INSERT … ON CONFLICT DO UPDATE`), поэтому повторные запуски не создают дублей.

Начать с чистой базы: `docker compose down -v && docker compose up --build`
(`-v` удаляет том с данными PostgreSQL).

## Каталог и источники данных

Все значения даны **на основу измерения** из источника. Чипсы, шоколад, яблоко, банан и
йогурт — на 100 г. Для Coca-Cola этикетка даёт значения на 100 мл. Подтверждённой плотности
нет, поэтому значения на 100 г не пересчитывались. Основа 100 мл хранится в базе и явно
показывается на сайте, а при сравнении с продуктами на 100 г разница не считается.

| Категория | Образец (slug) | Основа | Сахар, г | Соль, г | Жиры, г | Энергия, ккал | Источник |
|---|---|---|---|---|---|---|---|
| Чипсы | Lay's «Chips nature», 135 г (`lays-chips-nature`) | 100 г | 0,5 | 0,65 | 29 | 513 | [OFF 3168930171737](https://world.openfoodfacts.org/product/3168930171737), этикетка |
| Шоколад | Milka из альпийского молока, 100 г (`milka-alpine-milk`) | 100 г | 55 | 0,28 | 31 | 539 | [OFF 3045140105502](https://world.openfoodfacts.org/product/3045140105502), этикетка |
| Газ. напиток | Coca-Cola Original, 330 мл (`coca-cola-original`) | **100 мл** | 10,6 | 0 | 0 | 42 | [OFF 5449000214911](https://world.openfoodfacts.org/product/5449000214911), этикетка |
| Яблоко | USDA FDC 171688 «Apples, raw, with skin» (`apple-raw-usda`) | 100 г | 10,39 | 0,0025* | 0,17 | 52 | [USDA FDC](https://fdc.nal.usda.gov/food-details/171688/nutrients) |
| Банан | USDA FDC 173944 «Bananas, raw» (`banana-raw-usda`) | 100 г | 12,23 | 0,0025* | 0,33 | 89 | [USDA FDC](https://fdc.nal.usda.gov/food-details/173944/nutrients) |
| Йогурт | USDA FDC 171284 «Yogurt, plain, whole milk» (`yogurt-plain-whole-milk-usda`) | 100 г | 4,66 | 0,115* | 3,25 | 61 | [USDA FDC](https://fdc.nal.usda.gov/food-details/171284/nutrients) |

\* USDA даёт натрий, а не соль: соль (г) = натрий (мг) × 2,5 ÷ 1000 (1 мг → 0,0025 г; 46 мг → 0,115 г).
Сайт подписывает такие значения формулой пересчёта. Если показателя нет в источнике, в базе
хранится `NULL`, а на сайте показывается «Дерек жоқ» / «Данных нет» (сейчас у всех шести
образцов все четыре показателя есть).

Для значений с этикеток в базе хранится ссылка на запись Open Food Facts и прямая ссылка
на фото таблицы пищевой ценности — по ним показания можно проверить. Снимки записей на дату
получения (2026-12-08) лежат в `data/sources/`. Чтобы изменить каталог, отредактируйте
`backend/internal/database/seed/catalog.sql` (для изменения схемы добавьте новую миграцию
`backend/internal/database/migrations/000N_*.sql`) и перезапустите backend.

## API

| Метод | Путь | Ответ |
|---|---|---|
| GET | `/api/v1/products` | `{"products": [Product…]}` |
| GET | `/api/v1/products/:slug` | `Product`, либо `404 {"error":"product_not_found"}` |
| GET | `/healthz` | `{"status":"ok","database":"up"}` или 503 (внутри Docker-сети, наружу не проксируется) |

```json
{
  "slug": "yogurt-plain-whole-milk-usda",
  "category": { "slug": "yogurt", "name": { "kk": "Йогурт", "ru": "Йогурт" }, "icon": "🥛" },
  "name": { "kk": "…", "ru": "…" },
  "brand": null,
  "basis": { "amount": 100, "unit": "g" },
  "nutrients": {
    "sugar":  { "value": 4.66,  "unit": "g", "method": "source" },
    "salt":   { "value": 0.115, "unit": "g", "method": "sodium_x2.5", "sodiumMg": 46 },
    "fat":    { "value": 3.25,  "unit": "g", "method": "source" },
    "energy": { "value": 61,    "unit": "kcal", "method": "source" }
  },
  "source": { "kind": "database", "name": "USDA FoodData Central (SR Legacy)", "record": "FDC ID 171284 — …",
              "url": "https://fdc.nal.usda.gov/…", "labelImageUrl": null, "note": { "kk": "…", "ru": "…" },
              "retrievedAt": "2026-12-08" }
}
```

Каталог, карточки и сравнение используют один и тот же API: серверные компоненты Next.js
обращаются к Go-сервису внутри Docker-сети (`API_INTERNAL_URL`), браузер может обращаться
к нему через Caddy по `/api/v1/*`.

## Сканер

- Распознавание выполняется **в браузере** (TensorFlow.js); фото на сервер не отправляются.
- Модель — экспорт Teachable Machine для TensorFlow.js: `model.json`, `metadata.json`, `weights.bin`.
- Настройки (читаются при каждом запросе, менять можно без пересборки):
  - `SCANNER_MODEL_URL` — папка модели, по умолчанию `/models/prototype/`;
  - `SCANNER_CONFIDENCE_THRESHOLD` — порог уверенности, по умолчанию `0.7`. Ниже порога
    сайт пишет «Өнімді сенімді анықтау мүмкін болмады» / «Не удалось уверенно определить продукт».
- Соответствие меток модели и slug продуктов — `frontend/src/config/labels.ts`:
  `chips`, `chocolate`, `soda`, `apple`, `banana`, `yogurt`.
- Сканер определяет **категорию**, а кнопка открывает карточку **образца** этой категории
  из каталога. Это объяснено на странице.
- Обрабатываются ошибки: нет разрешения на камеру, камера не найдена или занята, сайт открыт
  не по HTTPS, модель не загрузилась, неподдерживаемый или повреждённый файл. После закрытия
  камеры, снимка или ухода со страницы все треки медиапотока останавливаются.
- **Камера на телефоне работает только по HTTPS** (браузеры дают `getUserMedia` лишь в
  защищённом контексте; исключение — `http://localhost`). На VPS HTTPS включает Caddy.
  В локальной сети по `http://192.168.x.x` камера на телефоне не включится — используйте загрузку фото.

### Подключение своей модели Teachable Machine

1. teachablemachine.withgoogle.com → Image Project → Standard image model.
2. Шесть классов с названиями `chips`, `chocolate`, `soda`, `apple`, `banana`, `yogurt`.
3. Train Model → Export Model → Tensorflow.js → Download.
4. Распакуйте `model.json`, `metadata.json`, `weights.bin` в `frontend/public/models/foodcheck/`.
5. В `.env`: `SCANNER_MODEL_URL=/models/foodcheck/`, затем `docker compose up --build`.
6. Откройте `/scanner/setup`: все проверки должны быть ✅.

### Прототипная модель и что проверено

Своей модели Teachable Machine у проекта пока нет, поэтому в `frontend/public/models/prototype/`
лежит прототип в том же формате. Он обучен скриптом `ml/` на 463 фото Wikimedia Commons
(та же базовая сеть, что у Teachable Machine) и проверен на 137 фото других авторов,
не входивших в обучение (подробно — `ml/EVALUATION.md`):

| Категория | Верно (top-1) |
|---|---|
| apple | 18 / 22 (82%) |
| chocolate | 20 / 27 (74%) |
| chips | 16 / 22 (73%) |
| soda | 14 / 22 (64%) |
| banana | 13 / 22 (59%) |
| yogurt | 11 / 22 (50%) |
| **всего** | **92 / 137 (67%)** |

При пороге 0.7 сайт показал категорию для 119 фото, из них верно 90 (76%), для 18 написал
«не удалось уверенно определить». Модель заметно переуверена: она уверенно ошибается на
витринах, фото с людьми и блюдах, где продукт — не главный объект. Это прототип для
демонстрации работы сканера, а не проверенный классификатор. **Модель, обученная на сайте
Teachable Machine, не проверялась.**

## Разработка без Docker

```bash
# PostgreSQL 17 где-нибудь доступен, например:
docker run -d --name fc-pg -e POSTGRES_USER=foodcheck -e POSTGRES_PASSWORD=foodcheck -e POSTGRES_DB=foodcheck -p 5432:5432 postgres:17-alpine

cd backend && DATABASE_URL="postgres://foodcheck:foodcheck@localhost:5432/foodcheck?sslmode=disable" go run ./cmd/server
cd frontend && npm install && API_INTERNAL_URL=http://localhost:8080 npm run dev   # http://localhost:3000
```

## Проверки

```bash
# backend
cd backend
gofmt -l . && go vet ./... && go test ./...
# + интеграционный тест на чистой базе (ВНИМАНИЕ: пересоздаёт схему public указанной базы)
TEST_DATABASE_URL="postgres://foodcheck:foodcheck@localhost:5432/foodcheck_test?sslmode=disable" go test -count=1 ./...

# frontend
cd frontend
npm run typecheck   # next typegen + tsc --noEmit
npm test            # логика сравнения (node:test)
npm run build

# браузерный smoke-тест работающего стека (нужен Google Chrome)
cd e2e && npm install
BASE_URL=http://localhost:8080 TEST_IMAGES=../ml/data/test node smoke.mjs
```

## CI/CD

- `.github/workflows/ci.yml` (pull request): gofmt, go vet, go test (включая интеграционный тест
  с сервисом PostgreSQL 17), typecheck, тесты и сборка Next.js, сборка обоих Docker-образов.
- `.github/workflows/publish.yml` (push в `main`): сборка и публикация
  `ghcr.io/<owner>/foodcheck-backend` и `ghcr.io/<owner>/foodcheck-frontend` с тегами `latest`
  и `sha-<коммит>`.

## Развёртывание на VPS

Пошаговая инструкция — [deployment/README.md](deployment/README.md): DNS → Docker → `.env`
(`DOMAIN`, `GHCR_OWNER`, `POSTGRES_PASSWORD`) → `docker compose pull && docker compose up -d`.
Caddy сам получает HTTPS-сертификат для домена. Фактический деплой не выполнялся: нужны параметры VPS.

## Ограничения

- Данные — справочные значения конкретных образцов (рецептуры разных стран и партий могут
  отличаться). Lay's, Milka и Coca-Cola взяты из записей Open Food Facts по фото этикеток.
- Сканер различает только 6 категорий и не определяет бренд или состав конкретного продукта.
- Админки нет: каталог меняется через seed и миграции. Мобильное приложение — вне MVP.
