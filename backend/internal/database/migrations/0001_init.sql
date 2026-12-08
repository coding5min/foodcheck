-- 0001: каталог категорий и образцов продуктов.
-- Все значения хранятся на "основу измерения" (basis_amount + basis_unit),
-- например 100 g или 100 ml. NULL означает «в источнике нет данных».

CREATE TABLE categories (
    slug        TEXT PRIMARY KEY CHECK (slug ~ '^[a-z0-9-]{1,64}$'),
    name_kk     TEXT NOT NULL,
    name_ru     TEXT NOT NULL,
    icon        TEXT NOT NULL DEFAULT '',
    sort_order  INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE products (
    id               BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    slug             TEXT NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9-]{1,64}$'),
    category_slug    TEXT NOT NULL REFERENCES categories (slug),
    name_kk          TEXT NOT NULL,
    name_ru          TEXT NOT NULL,
    brand            TEXT,

    basis_amount     NUMERIC(8, 2) NOT NULL CHECK (basis_amount > 0),
    basis_unit       TEXT NOT NULL CHECK (basis_unit IN ('g', 'ml')),

    -- Показатели на основу измерения. NULL = данных нет в источнике.
    sugar_g          NUMERIC(10, 4) CHECK (sugar_g >= 0),
    fat_g            NUMERIC(10, 4) CHECK (fat_g >= 0),
    energy_kcal      NUMERIC(10, 2) CHECK (energy_kcal >= 0),
    -- Соль, как указана в источнике (этикетка). Если источник даёт только
    -- натрий, salt_g остаётся NULL, а соль вычисляется сервисом из sodium_mg.
    salt_g           NUMERIC(10, 4) CHECK (salt_g >= 0),
    sodium_mg        NUMERIC(10, 2) CHECK (sodium_mg >= 0),

    -- Источник.
    source_kind      TEXT NOT NULL CHECK (source_kind IN ('label', 'database')),
    source_name      TEXT NOT NULL,
    source_record    TEXT NOT NULL,
    source_url       TEXT NOT NULL,
    label_image_url  TEXT,
    source_note_kk   TEXT NOT NULL DEFAULT '',
    source_note_ru   TEXT NOT NULL DEFAULT '',
    source_retrieved DATE NOT NULL,

    sort_order       INTEGER NOT NULL DEFAULT 0,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX products_category_idx ON products (category_slug);
