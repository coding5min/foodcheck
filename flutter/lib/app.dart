import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemNavigator;
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/catalog.dart';
import 'scanner/classifier.dart';
import 'scanner/picker.dart';
import 'ui/catalog_screen.dart';
import 'ui/compare_screen.dart';
import 'ui/home_screen.dart';
import 'ui/product_screen.dart';
import 'ui/scanner_screen.dart';
import 'ui/strings.dart';

enum AppTab { home, catalog, compare, scanner }

/// Shared navigation state: current tab, the two products being compared,
/// and one navigator per tab so the bottom bar stays visible.
class AppController extends ChangeNotifier {
  AppTab _tab = AppTab.home;
  AppTab get tab => _tab;

  String? compareA;
  String? compareB;

  final navigators = {
    for (final t in AppTab.values) t: GlobalKey<NavigatorState>(),
  };

  void selectTab(AppTab t) {
    if (t == _tab) {
      // Tapping the current tab again goes back to its first screen.
      navigators[t]!.currentState?.popUntil((r) => r.isFirst);
      return;
    }
    _tab = t;
    notifyListeners();
  }

  void openCatalog() {
    navigators[AppTab.catalog]!.currentState?.popUntil((r) => r.isFirst);
    selectTab(AppTab.catalog);
  }

  void openProduct(Product p) {
    final nav = navigators[AppTab.catalog]!.currentState;
    nav?.popUntil((r) => r.isFirst);
    _tab = AppTab.catalog;
    notifyListeners();
    nav?.push(ProductScreen.route(p));
  }

  /// "Осы тағамды салыстыру": put [slug] first; keep the second product only
  /// if it is a different one.
  void compareWith(String slug) {
    compareA = slug;
    if (compareB == slug) compareB = null;
    _tab = AppTab.compare;
    notifyListeners();
  }

  void setCompare({String? a, String? b}) {
    if (a != null) compareA = a;
    if (b != null) compareB = b;
    notifyListeners();
  }

  void swapCompare() {
    final t = compareA;
    compareA = compareB;
    compareB = t;
    notifyListeners();
  }

  /// Android back: pop inside the tab, then go to the home tab, then exit.
  bool handleBack() {
    final nav = navigators[_tab]!.currentState;
    if (nav != null && nav.canPop()) {
      nav.pop();
      return true;
    }
    if (_tab != AppTab.home) {
      _tab = AppTab.home;
      notifyListeners();
      return true;
    }
    return false;
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required this.catalog,
    required super.child,
  }) : super(notifier: controller);

  final Catalog catalog;

  static AppScope of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!;

  AppController get controller => notifier!;
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF2E9B5F),
    brightness: Brightness.light,
  );
  final base = ThemeData(colorScheme: scheme, useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: const Color(0xFFF6FAF5),
    textTheme: base.textTheme.apply(bodyColor: const Color(0xFF1C2A22)),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, 56),
        textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      labelTextStyle: WidgetStateProperty.all(
        const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
  );
}

class FoodCheckApp extends StatelessWidget {
  const FoodCheckApp({
    super.key,
    required this.catalog,
    required this.loadClassifier,
    this.pickImage = pickImageWithPlugin,
  });

  final Future<Catalog> catalog;
  final Future<FoodClassifier> Function() loadClassifier;
  final PickImage pickImage;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('kk'),
      supportedLocales: const [Locale('kk')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: buildTheme(),
      home: FutureBuilder<Catalog>(
        future: catalog,
        builder: (context, snap) {
          if (snap.hasError) {
            return const Scaffold(
              body: Center(child: Text(S.catalogLoadError)),
            );
          }
          if (!snap.hasData) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          return AppShell(
            catalog: snap.data!,
            loadClassifier: loadClassifier,
            pickImage: pickImage,
          );
        },
      ),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.catalog,
    required this.loadClassifier,
    required this.pickImage,
  });

  final Catalog catalog;
  final Future<FoodClassifier> Function() loadClassifier;
  final PickImage pickImage;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  final controller = AppController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Widget _tabNavigator(AppTab tab, Widget root) => Navigator(
    key: controller.navigators[tab],
    onGenerateRoute: (_) => MaterialPageRoute(builder: (_) => root),
  );

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      catalog: widget.catalog,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (!controller.handleBack()) SystemNavigator.pop();
          },
          child: Scaffold(
            body: IndexedStack(
              index: controller.tab.index,
              children: [
                _tabNavigator(AppTab.home, const HomeScreen()),
                _tabNavigator(AppTab.catalog, const CatalogScreen()),
                _tabNavigator(AppTab.compare, const CompareScreen()),
                _tabNavigator(
                  AppTab.scanner,
                  ScannerScreen(
                    loadClassifier: widget.loadClassifier,
                    pickImage: widget.pickImage,
                  ),
                ),
              ],
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: controller.tab.index,
              onDestinationSelected: (i) =>
                  controller.selectTab(AppTab.values[i]),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: S.tabHome,
                ),
                NavigationDestination(
                  icon: Icon(Icons.restaurant_menu_outlined),
                  selectedIcon: Icon(Icons.restaurant_menu),
                  label: S.tabCatalog,
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  selectedIcon: Icon(Icons.bar_chart),
                  label: S.tabCompare,
                ),
                NavigationDestination(
                  icon: Icon(Icons.document_scanner_outlined),
                  selectedIcon: Icon(Icons.document_scanner),
                  label: S.tabScanner,
                  tooltip: S.scannerTitle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
