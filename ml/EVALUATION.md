# Оценка прототипной модели сканера

Дата: 2026-12-08. Модель: `frontend/public/models/prototype/` (файлы, которые отдаёт сайт).

## Что это за модель

- Формат: экспорт Teachable Machine для TensorFlow.js (`model.json` + `weights.bin` + `metadata.json`).
- База: та же сеть, что использует Teachable Machine (MobileNetV2 α=0.35, 224 px), голова Dense(100) → Dense(6).
- **Обучена скриптом `ml/train.mjs`, а не на сайте Teachable Machine.** Модель, обученная на сайте TM, не проверялась.
- Обучение: 463 фото с Wikimedia Commons (+ зеркальные копии). Проверка: 137 других фото.
- Тестовые фото сделаны **другими авторами**, чем обучающие (разбиение по автору), и в обучении не участвовали.

## Итог

| Показатель | Значение |
|---|---|
| Верная категория (top-1), все тестовые фото | 92 из 137 — 67.2% |
| Фото с уверенностью ≥ 0.7 (сайт показывает категорию) | 119 из 137 — 86.9% |
| Из них верно | 90 из 119 — 75.6% |
| Ниже порога (сайт пишет «Не удалось уверенно определить продукт») | 18 |

## Как порог уверенности меняет результат

| Порог | Сайт показывает категорию | Из них верно | «Не удалось уверенно определить» |
|---|---|---|---|
| 0.5 | 136 из 137 | 92 — 67.6% | 1 |
| 0.6 | 134 из 137 | 92 — 68.7% | 3 |
| 0.7 (текущий) | 119 из 137 | 90 — 75.6% | 18 |
| 0.8 | 113 из 137 | 88 — 77.9% | 24 |
| 0.9 | 105 из 137 | 84 — 80.0% | 32 |
| 0.95 | 97 из 137 | 80 — 82.5% | 40 |

Порог выбран заранее (0.7) и по этой таблице не подбирался: она получена на тех же тестовых фото и нужна только для понимания компромисса.

## По категориям

| Категория | Тест-фото | Верно (top-1) | Полнота | Точность | Показано с уверенностью ≥ порога | Из них верно |
|---|---|---|---|---|---|---|
| chips | 22 | 16 | 72.7% | 51.6% | 19 | 15 |
| chocolate | 27 | 20 | 74.1% | 69.0% | 25 | 20 |
| soda | 22 | 14 | 63.6% | 63.6% | 15 | 14 |
| apple | 22 | 18 | 81.8% | 81.8% | 21 | 18 |
| banana | 22 | 13 | 59.1% | 86.7% | 19 | 13 |
| yogurt | 22 | 11 | 50.0% | 61.1% | 20 | 10 |

## Матрица ошибок (строка — правильный ответ, столбец — ответ модели)

| | chips | chocolate | soda | apple | banana | yogurt |
|---|---|---|---|---|---|---|
| **chips** | 16 | 3 | 1 | 0 | 0 | 2 |
| **chocolate** | 2 | 20 | 3 | 0 | 1 | 1 |
| **soda** | 2 | 2 | 14 | 0 | 0 | 4 |
| **apple** | 3 | 0 | 1 | 18 | 0 | 0 |
| **banana** | 2 | 2 | 1 | 4 | 13 | 0 |
| **yogurt** | 6 | 2 | 2 | 0 | 1 | 11 |

## Ошибки модели

| Фото (Wikimedia Commons) | Правильно | Модель | Уверенность | Сайт покажет |
|---|---|---|---|---|
| [Yogurt drinks in baskets.jpg](https://commons.wikimedia.org/wiki/File:Yogurt_drinks_in_baskets.jpg) | yogurt | soda | 100.0% | **неверную категорию** |
| [Kærlighedskugler.jpg](https://commons.wikimedia.org/wiki/File:K%C3%A6rlighedskugler.jpg) | banana | apple | 100.0% | **неверную категорию** |
| [Yoghurt seller 01.jpg](https://commons.wikimedia.org/wiki/File:Yoghurt_seller_01.jpg) | yogurt | chips | 100.0% | **неверную категорию** |
| [Carbonated Yogurt.jpg](https://commons.wikimedia.org/wiki/File:Carbonated_Yogurt.jpg) | yogurt | soda | 99.9% | **неверную категорию** |
| [Nordfrankreich11-11-016 Thalys.jpg](https://commons.wikimedia.org/wiki/File:Nordfrankreich11-11-016_Thalys.jpg) | yogurt | chips | 99.9% | **неверную категорию** |
| [One divine chocolate bar (5705953082).jpg](https://commons.wikimedia.org/wiki/File:One_divine_chocolate_bar_(5705953082).jpg) | chocolate | soda | 99.9% | **неверную категорию** |
| [Zutaten für Milchschokolade.jpg](https://commons.wikimedia.org/wiki/File:Zutaten_f%C3%BCr_Milchschokolade.jpg) | chocolate | yogurt | 99.1% | **неверную категорию** |
| [Manzanas cocinadas al horno. Gastronomía de los pueblos de la Plana de L'Arc (Castellón).jpg](https://commons.wikimedia.org/wiki/File:Manzanas_cocinadas_al_horno._Gastronom%C3%ADa_de_los_pueblos_de_la_Plana_de_L%27Arc_(Castell%C3%B3n).jpg) | apple | chips | 99.1% | **неверную категорию** |
| [Minibanana.jpg](https://commons.wikimedia.org/wiki/File:Minibanana.jpg) | banana | chips | 98.5% | **неверную категорию** |
| [2023 - Women in Tech HMZ 5068 (53331582698).jpg](https://commons.wikimedia.org/wiki/File:2023_-_Women_in_Tech_HMZ_5068_(53331582698).jpg) | chips | chocolate | 98.3% | **неверную категорию** |
| [Coca cola.jpg](https://commons.wikimedia.org/wiki/File:Coca_cola.jpg) | soda | yogurt | 97.9% | **неверную категорию** |
| [Flickr - cyclonebill - Chokolade (1).jpg](https://commons.wikimedia.org/wiki/File:Flickr_-_cyclonebill_-_Chokolade_(1).jpg) | chocolate | banana | 97.5% | **неверную категорию** |
| [Чипсы лейс с беконом.jpg](https://commons.wikimedia.org/wiki/File:%D0%A7%D0%B8%D0%BF%D1%81%D1%8B_%D0%BB%D0%B5%D0%B9%D1%81_%D1%81_%D0%B1%D0%B5%D0%BA%D0%BE%D0%BD%D0%BE%D0%BC.jpg) | chips | soda | 97.3% | **неверную категорию** |
| [MA.SS.Aourir 2018-08-11 (Awrir) 03.jpg](https://commons.wikimedia.org/wiki/File:MA.SS.Aourir_2018-08-11_(Awrir)_03.jpg) | banana | chips | 97.2% | **неверную категорию** |
| [Jurghot1.jpg](https://commons.wikimedia.org/wiki/File:Jurghot1.jpg) | yogurt | chocolate | 96.9% | **неверную категорию** |
| [Ape Freesco Bistro (Profilo 2).jpg](https://commons.wikimedia.org/wiki/File:Ape_Freesco_Bistro_(Profilo_2).jpg) | yogurt | chips | 96.2% | **неверную категорию** |
| [Big bananas.png](https://commons.wikimedia.org/wiki/File:Big_bananas.png) | banana | apple | 95.4% | **неверную категорию** |
| [Rotten apple under the tree.jpg](https://commons.wikimedia.org/wiki/File:Rotten_apple_under_the_tree.jpg) | apple | chips | 94.7% | **неверную категорию** |
| [Puente romera.JPG](https://commons.wikimedia.org/wiki/File:Puente_romera.JPG) | banana | apple | 94.4% | **неверную категорию** |
| [Lay's sponsorship of 2026 FIFA World Cup in Kaufland in Sanok — 02.jpg](https://commons.wikimedia.org/wiki/File:Lay%27s_sponsorship_of_2026_FIFA_World_Cup_in_Kaufland_in_Sanok_%E2%80%94_02.jpg) | chips | chocolate | 93.5% | **неверную категорию** |
| [Вид внутри магазина "Пятёрочка".jpg](https://commons.wikimedia.org/wiki/File:%D0%92%D0%B8%D0%B4_%D0%B2%D0%BD%D1%83%D1%82%D1%80%D0%B8_%D0%BC%D0%B0%D0%B3%D0%B0%D0%B7%D0%B8%D0%BD%D0%B0_%22%D0%9F%D1%8F%D1%82%D1%91%D1%80%D0%BE%D1%87%D0%BA%D0%B0%22.jpg) | chips | chocolate | 90.9% | **неверную категорию** |
| [Group enjoys a buffet with various food items including bananas and desserts in a dining setting.jpg](https://commons.wikimedia.org/wiki/File:Group_enjoys_a_buffet_with_various_food_items_including_bananas_and_desserts_in_a_dining_setting.jpg) | banana | chocolate | 85.6% | **неверную категорию** |
| [Making Yogurt (407042703).jpg](https://commons.wikimedia.org/wiki/File:Making_Yogurt_(407042703).jpg) | yogurt | chips | 84.9% | **неверную категорию** |
| [Yoghurt seller 02.jpg](https://commons.wikimedia.org/wiki/File:Yoghurt_seller_02.jpg) | yogurt | chips | 84.0% | **неверную категорию** |
| [Festival de la manzana en Bulán.jpg](https://commons.wikimedia.org/wiki/File:Festival_de_la_manzana_en_Bul%C3%A1n.jpg) | apple | chips | 80.9% | **неверную категорию** |
| [Yogurt 2014-01-28 01-31.jpg](https://commons.wikimedia.org/wiki/File:Yogurt_2014-01-28_01-31.jpg) | yogurt | chips | 79.6% | **неверную категорию** |
| [Earth to Table DInner with Gunnar Karl Gíslason (15015624954).jpg](https://commons.wikimedia.org/wiki/File:Earth_to_Table_DInner_with_Gunnar_Karl_G%C3%ADslason_(15015624954).jpg) | chocolate | chips | 78.8% | **неверную категорию** |
| [Layali Laban (yaourt libanais).jpg](https://commons.wikimedia.org/wiki/File:Layali_Laban_(yaourt_libanais).jpg) | yogurt | banana | 74.3% | **неверную категорию** |
| [Galler chocolade.JPG](https://commons.wikimedia.org/wiki/File:Galler_chocolade.JPG) | chocolate | soda | 70.6% | **неверную категорию** |
| [ATE83 at Gillies Ave S, Wuhu St (20190118135213).jpg](https://commons.wikimedia.org/wiki/File:ATE83_at_Gillies_Ave_S,_Wuhu_St_(20190118135213).jpg) | chips | yogurt | 69.9% | «не удалось уверенно определить» |
| [HK Sunday night West Kln Promenade 維他 Vita Soft Drink Vending Machine Lemon Tea 02.JPG](https://commons.wikimedia.org/wiki/File:HK_Sunday_night_West_Kln_Promenade_%E7%B6%AD%E4%BB%96_Vita_Soft_Drink_Vending_Machine_Lemon_Tea_02.JPG) | soda | yogurt | 69.7% | «не удалось уверенно определить» |
| [Pepsi Fridge At La Cage Aux Sports.JPG](https://commons.wikimedia.org/wiki/File:Pepsi_Fridge_At_La_Cage_Aux_Sports.JPG) | soda | yogurt | 69.2% | «не удалось уверенно определить» |
| [Coconut Log Gluten-Free Chocolate Bars on the North Counter Display at D'lish Fish of Port Melbourne.jpg](https://commons.wikimedia.org/wiki/File:Coconut_Log_Gluten-Free_Chocolate_Bars_on_the_North_Counter_Display_at_D%27lish_Fish_of_Port_Melbourne.jpg) | chocolate | chips | 68.5% | «не удалось уверенно определить» |
| [Food and beverage stand, New York City, 7 November 2020.jpg](https://commons.wikimedia.org/wiki/File:Food_and_beverage_stand,_New_York_City,_7_November_2020.jpg) | soda | yogurt | 68.3% | «не удалось уверенно определить» |
| [Kickapoo Joy Juice 3.jpg](https://commons.wikimedia.org/wiki/File:Kickapoo_Joy_Juice_3.jpg) | soda | chips | 67.8% | «не удалось уверенно определить» |
| [Black-banana.JPG](https://commons.wikimedia.org/wiki/File:Black-banana.JPG) | banana | chocolate | 67.5% | «не удалось уверенно определить» |
| [Banana leaf rice dish.jpg](https://commons.wikimedia.org/wiki/File:Banana_leaf_rice_dish.jpg) | banana | soda | 67.1% | «не удалось уверенно определить» |
| [Obstteller.JPG](https://commons.wikimedia.org/wiki/File:Obstteller.JPG) | soda | chips | 66.4% | «не удалось уверенно определить» |
| [Milchschokolade Läderach.jpg](https://commons.wikimedia.org/wiki/File:Milchschokolade_L%C3%A4derach.jpg) | chocolate | soda | 66.2% | «не удалось уверенно определить» |
| [Bag of potato chips Steven Universe.png](https://commons.wikimedia.org/wiki/File:Bag_of_potato_chips_Steven_Universe.png) | chips | yogurt | 64.7% | «не удалось уверенно определить» |
| [Gammedeproduits.JPG](https://commons.wikimedia.org/wiki/File:Gammedeproduits.JPG) | yogurt | chocolate | 64.6% | «не удалось уверенно определить» |
| [Preparing fresh fruit for a smoothie in a bright kitchen space with colorful ingredients spread across a countertop.jpg](https://commons.wikimedia.org/wiki/File:Preparing_fresh_fruit_for_a_smoothie_in_a_bright_kitchen_space_with_colorful_ingredients_spread_across_a_countertop.jpg) | banana | apple | 62.9% | «не удалось уверенно определить» |
| [Moniliosis Монилиоз 7465.jpg](https://commons.wikimedia.org/wiki/File:Moniliosis_%D0%9C%D0%BE%D0%BD%D0%B8%D0%BB%D0%B8%D0%BE%D0%B7_7465.jpg) | apple | soda | 59.7% | «не удалось уверенно определить» |
| [Pegasus meal (LRM 20191210 120559).jpg](https://commons.wikimedia.org/wiki/File:Pegasus_meal_(LRM_20191210_120559).jpg) | soda | chocolate | 51.6% | «не удалось уверенно определить» |
| [Pine needles candy and drink.jpg](https://commons.wikimedia.org/wiki/File:Pine_needles_candy_and_drink.jpg) | soda | chocolate | 36.5% | «не удалось уверенно определить» |

## Ограничения

- Фото Commons — это в основном «чистые» снимки продуктов; фото с телефона в классе могут распознаваться хуже.
- Класс «soda» собран в основном из бутылок и банок колы; другие газированные напитки модель может не узнать.
- Модель определяет только категорию. Состав в карточке — справочные данные одного образца из каталога.
- Для защиты проекта лучше обучить модель в Teachable Machine на собственных фото и повторить эту проверку.

Полные результаты по каждому фото: `ml/evaluation.json`. Повторить: `cd ml && npm run evaluate`.
