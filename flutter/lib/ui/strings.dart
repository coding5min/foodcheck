// All interface text (Kazakh).

import '../data/catalog.dart';

abstract final class S {
  static const appName = 'FoodCheck AI';
  static const slogan = 'Тағамды таны, құрамын біл, дұрыс таңдау жаса!';
  static const homeIntro =
      'Күнделікті тағамдардың құрамын біліп, оларды салыстырып, '
      'жасанды интеллект суретке қарап тағамды қалай танитынын байқап көр.';
  static const start = 'Бастау';
  static const homeCatalog =
      'Алты тағамның қант, тұз, май және калория мөлшері';
  static const homeCompare =
      'Екі тағамды бірдей көрсеткіштер бойынша салыстыру';
  static const homeScanner = 'Тағамды фото бойынша тану';

  static const tabHome = 'Басты бет';
  static const tabCatalog = 'Тағамдар';
  static const tabCompare = 'Салыстыру';
  static const tabScanner = 'Сканер';
  static const scannerTitle = 'AI Food Scanner';

  static const loading = 'Жүктелуде…';
  static const catalogLoadError = 'Тағамдар тізімін ашу мүмкін болмады.';
  static const catalogHint =
      'Тағамды таңдап, құрамын қара. Барлық мәндер 100 г-ге берілген.';

  static String per(Basis b) => '${fmtAmount(b.amount)} ${unit(b.unit)} үшін';
  static String unit(String u) => switch (u) {
    'g' => 'г',
    'ml' => 'мл',
    'kcal' => 'ккал',
    'mg' => 'мг',
    _ => u,
  };

  static String nutrient(NutrientKey k) => switch (k) {
    NutrientKey.sugar => 'Қант',
    NutrientKey.salt => 'Тұз',
    NutrientKey.fat => 'Майлар',
    NutrientKey.energy => 'Калориялылығы',
  };

  static const noData = 'Дерек жоқ';
  static String saltFromSodium(double sodiumMg) =>
      'Натрийден есептелді: ${fmt(sodiumMg)} мг × 2,5';

  static const sample = 'Үлгі';
  static const brand = 'Бренд';
  static const source = 'Дереккөз';
  static const sourceLabel = 'Қаптамадағы этикетка';
  static const sourceDatabase = 'Ашық дерекқор';
  static const record = 'Жазба';
  static const link = 'Сілтеме';
  static const retrieved = 'Алынған күні';
  static const photo = 'Сурет';
  static const compareThis = 'Осы тағамды салыстыру';

  static const compareTitle = 'Екі тағамды салыстыру';
  static const compareFirst = 'Бірінші тағам';
  static const compareSecond = 'Екінші тағам';
  static const comparePick = 'Тағамды таңдаңыз';
  static const comparePickBoth = 'Салыстыру үшін екі тағамды таңдаңыз.';
  static const compareSame =
      'Бір тағамды өзімен салыстыруға болмайды. Басқа тағамды таңдаңыз.';
  static const compareSwap = 'Орындарын ауыстыру';
  static const compareBasisDiffers =
      'Бұл тағамдардың мәндері әр түрлі мөлшерге берілген, сондықтан айырмасы есептелмейді.';
  static const compareMissing = 'Бір тағамда бұл көрсеткіш бойынша дерек жоқ.';
  static String compareBarsNote(Basis b) =>
      'Мәндер ${per(b)}. Әр жолақтың өз шкаласы бар: үлкен мән — толық жолақ.';
  static String moreIn(String name, String what, String amount) =>
      '$name: $what $amount көп';
  static const equal = 'Екеуінде бірдей';

  static const scannerIntro =
      'Тағамды суретке түсір немесе галереядан фото таңда. '
      'Фото тек телефонның ішінде өңделеді, интернет керек емес.';
  static const scannerClasses = 'Модель танитын 6 санат:';
  static const camera = 'Камера';
  static const gallery = 'Галерея';
  static const modelLoading = 'Модель жүктелуде…';
  static const modelError =
      'Модельді жүктеу мүмкін болмады. Каталог пен салыстыру жұмыс істей береді.';
  static const analyzing = 'Фото талдануда…';
  static const prototypeNote =
      'Бұл — прототип модель. Ол Wikimedia Commons-тағы 463 фотомен оқытылған; '
      'оқуға кірмеген 137 фотода 67% жағдайда дұрыс тапты. Дүкен сөресі, '
      'адамдар бар немесе тағам кішкентай фотоларда жиі қателеседі.';
  static const explanation =
      'Модель фото бойынша тек тағамның санатын анықтайды (мысалы, «шоколад»), '
      'нақты өнімді немесе брендті емес. Көрсеткіштер анықтамалық каталогтағы үлгіден алынады.';
  static const recognized = 'Бұл, менің ойымша:';
  static String confidence(double v) => 'Сенімділік: ${(v * 100).round()}%';
  static const openCard = 'Тағам карточкасын ашу';
  static const unsureTitle = 'Сенімді емеспін';
  static String unsureBody(String guess, double v) =>
      'Ең жақын болжам — $guess (${(v * 100).round()}%), бірақ бұл жеткіліксіз. '
      'Тағамды жақынырақ, жарық жерде, бір өзін ғана түсіріп көр немесе тізімнен таңда.';
  static const unknownTitle = 'Тағам танылмады';
  static String unknownBody(String label) =>
      'Модель «$label» деп жауап берді, бірақ мұндай тағам каталогта жоқ. '
      'Қайта түсіріп көр немесе тағамды тізімнен таңда.';
  static const retake = 'Қайта түсіру';
  static const chooseManually = 'Тізімнен таңдау';
  static const allGuesses = 'Барлық болжамдар';
  static const cancelled = 'Фото таңдалмады. Қайталап көр.';
  static const cameraDenied =
      'Камераға рұқсат жоқ. Телефон баптауларында (Settings → FoodCheck AI) '
      'камераға рұқсат бер немесе фотоны галереядан таңда.';
  static const galleryDenied =
      'Галереяға рұқсат жоқ. Телефон баптауларында фотоларға рұқсат бер немесе камераны қолдан.';
  static const noCamera =
      'Бұл құрылғыда камера табылмады. Фотоны галереядан таңда.';
  static const unsupportedImage =
      'Бұл файлды сурет ретінде оқу мүмкін болмады. JPEG немесе PNG фото таңда.';
  static const processingError =
      'Фотоны өңдеу кезінде қате шықты. Қайталап көр.';
  static const pickError = 'Фотоны алу мүмкін болмады. Қайталап көр.';
}

/// Kazakh number style: decimal comma, no trailing zeros. Small values keep
/// more digits so 0,0025 g of salt does not turn into 0.
String fmt(double v) {
  if (v == 0) return '0';
  final digits = v.abs() < 1 ? 4 : 2;
  var s = v.toStringAsFixed(digits);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s.replaceAll('.', ',');
}

String fmtAmount(double v) => fmt(v);

String fmtNutrient(Nutrient n) =>
    n.value == null ? S.noData : '${fmt(n.value!)} ${S.unit(n.unit)}';
