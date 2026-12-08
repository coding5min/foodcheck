-- Начальное наполнение каталога. Выполняется при каждом запуске сервера.
-- Идемпотентно: INSERT ... ON CONFLICT (slug) DO UPDATE, поэтому повторный
-- запуск не создаёт дублей, а правки в этом файле обновляют существующие строки.
-- Снимки исходных записей лежат в data/sources/ в корне репозитория.

INSERT INTO categories (slug, name_kk, name_ru, icon, sort_order) VALUES
    ('chips',     'Чипсы',            'Чипсы',                 '🍟', 1),
    ('chocolate', 'Шоколад',          'Шоколад',               '🍫', 2),
    ('soda',      'Газдалған сусын',  'Газированный напиток',  '🥤', 3),
    ('apple',     'Алма',             'Яблоко',                '🍎', 4),
    ('banana',    'Банан',            'Банан',                 '🍌', 5),
    ('yogurt',    'Йогурт',           'Йогурт',                '🥛', 6)
ON CONFLICT (slug) DO UPDATE SET
    name_kk = EXCLUDED.name_kk,
    name_ru = EXCLUDED.name_ru,
    icon = EXCLUDED.icon,
    sort_order = EXCLUDED.sort_order;

INSERT INTO products (
    slug, category_slug, name_kk, name_ru, brand,
    basis_amount, basis_unit,
    sugar_g, fat_g, energy_kcal, salt_g, sodium_mg,
    source_kind, source_name, source_record, source_url, label_image_url,
    source_note_kk, source_note_ru, source_retrieved, sort_order
) VALUES
(
    'lays-chips-nature', 'chips',
    'Lay''s «Chips nature» картоп чипсысы, тұзды (135 г)',
    'Картофельные чипсы Lay''s «Chips nature», с солью (135 г)',
    'Lay''s (PepsiCo)',
    100, 'g',
    0.5, 29, 513, 0.65, NULL,
    'label', 'Open Food Facts',
    'Open Food Facts, штрихкод 3168930171737 — Lay''s «Chips nature», 135 g (Франция нарығы)',
    'https://world.openfoodfacts.org/product/3168930171737',
    'https://images.openfoodfacts.org/images/products/316/893/017/1737/nutrition_fr.45.400.jpg',
    'Мәндер қаптамадағы тағамдық құндылық кестесінен алынған (100 г-ге). Кестенің фотосы Open Food Facts жазбасында бар. Тұз этикеткада тікелей көрсетілген.',
    'Значения взяты из таблицы пищевой ценности на упаковке (на 100 г). Фото таблицы есть в записи Open Food Facts. Соль указана на этикетке напрямую.',
    '2026-12-08', 1
),
(
    'milka-alpine-milk', 'chocolate',
    'Milka сүтті шоколады, альпі сүтімен (100 г)',
    'Молочный шоколад Milka из альпийского молока (100 г)',
    'Milka (Mondelēz)',
    100, 'g',
    55, 31, 539, 0.28, NULL,
    'label', 'Open Food Facts',
    'Open Food Facts, штрихкод 3045140105502 — Milka «Chocolat au lait du pays alpin», 100 g',
    'https://world.openfoodfacts.org/product/3045140105502',
    'https://images.openfoodfacts.org/images/products/304/514/010/5502/nutrition_fr.593.400.jpg',
    'Мәндер қаптамадағы тағамдық құндылық кестесінен алынған (100 г-ге). Кестенің фотосы Open Food Facts жазбасында бар. Тұз этикеткада тікелей көрсетілген.',
    'Значения взяты из таблицы пищевой ценности на упаковке (на 100 г). Фото таблицы есть в записи Open Food Facts. Соль указана на этикетке напрямую.',
    '2026-12-08', 2
),
(
    'coca-cola-original', 'soda',
    'Coca-Cola Original, банкі (330 мл)',
    'Coca-Cola Original, банка (330 мл)',
    'Coca-Cola',
    100, 'ml',
    10.6, 0, 42, 0, NULL,
    'label', 'Open Food Facts',
    'Open Food Facts, штрихкод 5449000214911 — Coca-Cola Original, 330 ml',
    'https://world.openfoodfacts.org/product/5449000214911',
    'https://images.openfoodfacts.org/images/products/544/900/021/4911/nutrition_en.134.400.jpg',
    'Этикеткада мәндер 100 мл-ге берілген. Сусынның тығыздығы бойынша расталған дерек болмағандықтан, 100 г-ге қайта есептелмеді: негізі — 100 мл.',
    'На этикетке значения указаны на 100 мл. Подтверждённых данных о плотности напитка нет, поэтому пересчёт на 100 г не выполнялся: основа — 100 мл.',
    '2026-12-08', 3
),
(
    'apple-raw-usda', 'apple',
    'Алма, шикі, қабығымен (USDA FDC 171688)',
    'Яблоко, сырое, с кожурой (USDA FDC 171688)',
    NULL,
    100, 'g',
    10.39, 0.17, 52, NULL, 1,
    'database', 'USDA FoodData Central (SR Legacy)',
    'FDC ID 171688 — «Apples, raw, with skin (Includes foods for USDA''s Food Distribution Program)»',
    'https://fdc.nal.usda.gov/food-details/171688/nutrients',
    NULL,
    'Ашық дерекқор жазбасы, мәндер 100 г-ге. Дерекқорда тұз емес, натрий берілген (1 мг); тұз есептелген.',
    'Запись открытой базы, значения на 100 г. В базе указан натрий (1 мг), а не соль; соль рассчитана.',
    '2026-12-08', 4
),
(
    'banana-raw-usda', 'banana',
    'Банан, шикі (USDA FDC 173944)',
    'Банан, сырой (USDA FDC 173944)',
    NULL,
    100, 'g',
    12.23, 0.33, 89, NULL, 1,
    'database', 'USDA FoodData Central (SR Legacy)',
    'FDC ID 173944 — «Bananas, raw»',
    'https://fdc.nal.usda.gov/food-details/173944/nutrients',
    NULL,
    'Ашық дерекқор жазбасы, мәндер 100 г-ге. Дерекқорда тұз емес, натрий берілген (1 мг); тұз есептелген.',
    'Запись открытой базы, значения на 100 г. В базе указан натрий (1 мг), а не соль; соль рассчитана.',
    '2026-12-08', 5
),
(
    'yogurt-plain-whole-milk-usda', 'yogurt',
    'Табиғи йогурт, қоспасыз, толық майлы сүттен (USDA FDC 171284)',
    'Йогурт натуральный, без добавок, из цельного молока (USDA FDC 171284)',
    NULL,
    100, 'g',
    4.66, 3.25, 61, NULL, 46,
    'database', 'USDA FoodData Central (SR Legacy)',
    'FDC ID 171284 — «Yogurt, plain, whole milk»',
    'https://fdc.nal.usda.gov/food-details/171284/nutrients',
    NULL,
    'Ашық дерекқор жазбасы, мәндер 100 г-ге. Дерекқорда тұз емес, натрий берілген (46 мг); тұз есептелген.',
    'Запись открытой базы, значения на 100 г. В базе указан натрий (46 мг), а не соль; соль рассчитана.',
    '2026-12-08', 6
)
ON CONFLICT (slug) DO UPDATE SET
    category_slug    = EXCLUDED.category_slug,
    name_kk          = EXCLUDED.name_kk,
    name_ru          = EXCLUDED.name_ru,
    brand            = EXCLUDED.brand,
    basis_amount     = EXCLUDED.basis_amount,
    basis_unit       = EXCLUDED.basis_unit,
    sugar_g          = EXCLUDED.sugar_g,
    fat_g            = EXCLUDED.fat_g,
    energy_kcal      = EXCLUDED.energy_kcal,
    salt_g           = EXCLUDED.salt_g,
    sodium_mg        = EXCLUDED.sodium_mg,
    source_kind      = EXCLUDED.source_kind,
    source_name      = EXCLUDED.source_name,
    source_record    = EXCLUDED.source_record,
    source_url       = EXCLUDED.source_url,
    label_image_url  = EXCLUDED.label_image_url,
    source_note_kk   = EXCLUDED.source_note_kk,
    source_note_ru   = EXCLUDED.source_note_ru,
    source_retrieved = EXCLUDED.source_retrieved,
    sort_order       = EXCLUDED.sort_order,
    updated_at       = now();
