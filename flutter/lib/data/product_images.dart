// Bundled product pictures (offline) and their authors/licences.
// Keyed by category slug, so a refreshed catalog keeps its pictures.

class ProductImage {
  const ProductImage({
    required this.asset,
    required this.credit,
    required this.license,
    required this.url,
  });

  final String asset;
  final String credit;
  final String license;
  final String url;
}

const productImages = <String, ProductImage>{
  'chips': ProductImage(
    asset: 'assets/images/chips.jpg',
    credit: 'Open Food Facts, 3168930171737 қаптамасының фотосы',
    license: 'CC BY-SA 3.0',
    url: 'https://world.openfoodfacts.org/product/3168930171737',
  ),
  'chocolate': ProductImage(
    asset: 'assets/images/chocolate.jpg',
    credit: 'Open Food Facts, 3045140105502 қаптамасының фотосы',
    license: 'CC BY-SA 3.0',
    url: 'https://world.openfoodfacts.org/product/3045140105502',
  ),
  'soda': ProductImage(
    asset: 'assets/images/soda.jpg',
    credit: 'Corn cheese, Wikimedia Commons «Glass of cola.jpg»',
    license: 'CC BY-SA 4.0',
    url: 'https://commons.wikimedia.org/wiki/File:Glass_of_cola.jpg',
  ),
  'apple': ProductImage(
    asset: 'assets/images/apple.jpg',
    credit: 'Abhijit Tembhekar, Wikimedia Commons «Red Apple.jpg»',
    license: 'CC BY 2.0',
    url: 'https://commons.wikimedia.org/wiki/File:Red_Apple.jpg',
  ),
  'banana': ProductImage(
    asset: 'assets/images/banana.jpg',
    credit: 'Evan-Amos, Wikimedia Commons «Banana-Single.jpg»',
    license: 'CC BY-SA 3.0',
    url: 'https://commons.wikimedia.org/wiki/File:Banana-Single.jpg',
  ),
  'yogurt': ProductImage(
    asset: 'assets/images/yogurt.jpg',
    credit: 'Rainer Zenz, Wikimedia Commons «Joghurt.jpg»',
    license: 'CC BY-SA 3.0',
    url: 'https://commons.wikimedia.org/wiki/File:Joghurt.jpg',
  ),
};
