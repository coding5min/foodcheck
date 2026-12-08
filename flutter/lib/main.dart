import 'package:flutter/material.dart';

import 'app.dart';
import 'data/catalog.dart';
import 'scanner/classifier.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    FoodCheckApp(
      catalog: Catalog.load(),
      loadClassifier: TfjsFoodClassifier.load,
    ),
  );
}
