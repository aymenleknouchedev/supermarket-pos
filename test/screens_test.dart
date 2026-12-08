import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supermarket_pos/app.dart';
import 'package:supermarket_pos/core/i18n.dart';
import 'package:supermarket_pos/data/db.dart';
import 'package:supermarket_pos/data/models.dart';
import 'package:supermarket_pos/state/pos.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
  }
  await cairo.load();
}

const _digitKeys = [
  LogicalKeyboardKey.digit0, LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3, //
  LogicalKeyboardKey.digit4, LogicalKeyboardKey.digit5, LogicalKeyboardKey.digit6, LogicalKeyboardKey.digit7,
  LogicalKeyboardKey.digit8, LogicalKeyboardKey.digit9,
];

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });
  late Pos pos;
  setUp(() => pos = Pos(Db.memory()));
  tearDown(() => pos.db.close());

  Product named(String n) => pos.products.firstWhere((p) => p.name == n);

  Future<void> start(WidgetTester tester, [Size size = const Size(1366, 768)]) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PosApp(pos));
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String digits) async {
    for (final ch in digits.split('')) {
      await tester.sendKeyEvent(_digitKeys[int.parse(ch)]);
    }
    await tester.pumpAndSettle();
  }

  /// A scanner is a keyboard that types very fast and ends with Enter.
  Future<void> scan(WidgetTester tester, String code) async {
    await type(tester, code);
    await press(tester, LogicalKeyboardKey.enter);
  }

  Future<void> touch(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('a scan never pays; Enter pressed by the cashier does', (tester) async {
    pos.saveProduct(const Product(name: 'عصير', price: 90, barcode: '6130001'));
    await start(tester);
    await scan(tester, '6130001');
    await scan(tester, '6130001');
    expect(pos.total, 180);
    expect(pos.paid, isNull);
    await press(tester, LogicalKeyboardKey.enter);
    expect(pos.paid!.total, 180);
    expect(find.text('تراجع'), findsOneWidget);
  });

  testWidgets('a scan on another page returns to the till and sells', (tester) async {
    pos.setPin('12345');
    pos.saveProduct(const Product(name: 'عصير', price: 90, barcode: '6130001'));
    await start(tester);
    await touch(tester, find.text('الإعدادات'));
    // Touched, not typed: test keystrokes carry no time, so they would run into the scan.
    for (final d in '12345'.split('')) {
      await touch(tester, find.text(d).last);
    }
    await tester.ensureVisible(find.text('مورّد جديد'));
    await tester.pumpAndSettle();
    await touch(tester, find.text('مورّد جديد'));
    await scan(tester, '6130001');
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('طابعة التذاكر 80mm'), findsNothing);
    expect(pos.total, 90);
    await touch(tester, find.text('المزيد'));
    await scan(tester, '6130001');
    expect(find.text('آخر الفواتير'), findsNothing);
    expect(pos.total, 180);
  });

  testWidgets('pages that use the scanner keep their scans', (tester) async {
    pos.saveProduct(const Product(name: 'عصير', price: 90, cost: 60, stock: 4, barcode: '6130001'));
    await start(tester);
    await touch(tester, find.text('السلع'));
    await scan(tester, '6130001');
    expect(find.text('أضف الكمية'), findsOneWidget);
    expect(pos.total, 0);
  });

  testWidgets('selling on credit from the till', (tester) async {
    await start(tester);
    await touch(tester, find.text('خبز'));
    await touch(tester, find.text('بالدين'));
    await touch(tester, find.text('زبون جديد'));
    await tester.enterText(find.byType(TextField), 'علي');
    await touch(tester, find.text('حفظ'));
    expect(pos.customers.single.balance, 15);
    expect(find.textContaining('بالدين على علي'), findsOneWidget);
    await touch(tester, find.text('الكريدي'));
    await touch(tester, find.text('تسديد'));
    await type(tester, '10');
    await touch(tester, find.text('تسجيل الدفع'));
    expect(pos.customers.single.balance, 5);
  });

  testWidgets('a worker records an expense', (tester) async {
    await start(tester);
    await touch(tester, find.text('الصندوق'));
    await touch(tester, find.byKey(const ValueKey('move expense')));
    await type(tester, '500');
    await touch(tester, find.text('التالي'));
    await tester.enterText(find.byType(TextField), 'نقل');
    await touch(tester, find.text('حفظ'));
    final m = pos.db.moves(pos.now()).single;
    expect((m.kind, m.amount), ('expense', 500));
  });

  testWidgets('an unknown barcode opens the new product window', (tester) async {
    await start(tester);
    await scan(tester, '9990001');
    expect(find.text('منتج غير مسجّل، أضفه'), findsOneWidget);
    expect(find.text('الأيقونة'), findsNothing);
    await tester.enterText(find.byType(TextField), 'شاي');
    await touch(tester, find.text('الكمية'));
    await type(tester, '12');
    await touch(tester, find.text('سعر الشراء'));
    await type(tester, '100');
    await touch(tester, find.text('سعر البيع'));
    await type(tester, '130');
    await touch(tester, find.text('حفظ'));
    final p = pos.byBarcode('9990001')!;
    expect((p.name, p.stock, p.cost, p.price, p.pinned), ('شاي', 12, 100, 130, false));
    expect(pos.total, 130);
  });

  testWidgets('a home screen product needs no barcode and wears a chosen icon', (tester) async {
    await start(tester);
    await touch(tester, find.text('السلع'));
    await touch(tester, find.text('منتج جديد'));
    await tester.enterText(find.byType(TextField), 'دجاج');
    await touch(tester, find.text('الأيقونة'));
    await touch(tester, find.byKey(const Key('icon chicken')));
    await touch(tester, find.text('سعر البيع'));
    await type(tester, '450');
    await touch(tester, find.text('حفظ'));
    final p = named('دجاج');
    expect((p.barcode, p.pinned, p.art, p.price), (null, true, 'chicken', 450));
  });

  testWidgets('an empty shelf asks for the new goods before selling', (tester) async {
    pos.saveProduct(const Product(name: 'عصير', price: 90, cost: 60, stock: 0, barcode: '6130001'));
    await start(tester);
    await scan(tester, '6130001');
    expect(find.text('أضف الكمية'), findsOneWidget);
    await type(tester, '5');
    await touch(tester, find.text('أضف الكمية'));
    expect(pos.byBarcode('6130001')!.stock, 5);
    expect(pos.total, 90);
  });

  testWidgets('weighed product asks for grams', (tester) async {
    await start(tester, const Size(1920, 1080));
    await touch(tester, find.text('بطاطا'));
    await touch(tester, find.text('كيلوين'));
    await press(tester, LogicalKeyboardKey.enter);
    expect(pos.total, 170);
  });

  testWidgets('another customer from the screen', (tester) async {
    await start(tester);
    await touch(tester, find.text('خبز'));
    await touch(tester, find.text('زبون آخر'));
    await touch(tester, find.text('كرواسون'));
    expect(pos.total, 40);
    await touch(tester, find.byKey(const ValueKey('customer 1')));
    expect(pos.total, 15);
  });

  testWidgets('the owner pages ask for the PIN', (tester) async {
    pos.setPin('12345');
    await start(tester);
    await touch(tester, find.text('التحليلات'));
    await type(tester, '00000');
    expect(find.text('الرمز غير صحيح'), findsOneWidget);
    await type(tester, '12345');
    expect(find.text('طباعة الحصيلة'), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.text('طباعة الحصيلة'), findsNothing);
  });

  testWidgets('the owner switches to French in the settings and back', (tester) async {
    pos.setPin('12345');
    await start(tester);
    await touch(tester, find.text('الإعدادات'));
    await type(tester, '12345');
    await touch(tester, find.text('Français'));
    // The settings stay open, now in French and read left to right.
    expect(find.text('Réglages'), findsOneWidget);
    expect(Directionality.of(tester.element(find.text('Réglages'))), TextDirection.ltr);
    expect(pos.text('lang'), 'fr');
    await press(tester, LogicalKeyboardKey.escape);
    expect(find.text('Payer'), findsOneWidget);
    expect(find.text('Statistiques'), findsOneWidget);

    await touch(tester, find.text('Réglages'));
    await type(tester, '12345');
    await touch(tester, find.text('العربية'));
    expect(find.text('الإعدادات'), findsWidgets);
    expect(Directionality.of(tester.element(find.text('الإعدادات').first)), TextDirection.rtl);
  });

  test('a French receipt reads left to right with French words', () async {
    pos.set('lang', 'fr');
    pos.add(CartLine.of(named('خبز'), 2));
    pos.pay();
    final sale = pos.paid!;
    final doc = pos.receiptFor(sale, pos.db.saleLines(sale.id));
    expect(doc.text, contains('Merci de votre visite'));
    expect(doc.text, contains('DA'));
  });

  // Layout overflows fail the test, so just opening each screen checks it fits.
  for (final language in ['ar', 'fr']) {
    for (final size in const [Size(1024, 768), Size(1366, 768), Size(1920, 1080)]) {
      testWidgets('every screen fits $size in $language', (tester) async {
        pos.set('lang', language);
        pos.setPin('12345');
        final s = pos.saveSupplier(const Supplier(name: 'مؤسسة النور للمواد الغذائية', phone: '0550123456'));
        pos.saveProduct(
          Product(
            name: 'عصير برتقال طبيعي 1 لتر',
            price: 190,
            cost: 150,
            stock: 2,
            supplierId: s,
            expiry: pos.now().add(const Duration(days: 2)),
          ),
        );
        final ali = pos.customer(pos.saveCustomer(const Customer(name: 'علي', phone: '0661223344')))!;
        pos.addMove('expense', 300, 'كهرباء');
        for (final n in ['حليب كيس', 'خبز', 'قهوة 250 غ', 'كرواسون', 'بيض', 'مطلوع', 'مشروب غازي']) {
          pos.add(CartLine.of(named(n), 3));
        }
        pos.pay(on: ali);
        for (var i = 0; i < Pos.maxBills; i++) {
          pos.add(CartLine.of(named('خبز'), 1200));
          pos.newCustomer();
        }
        pos.add(CartLine.of(named('كرواسون'), 3));
        await start(tester, size);

        Future<void> close() => touch(tester, find.byIcon(Icons.close).last);
        for (final label in [
          tr('بحث', 'Rechercher'),
          tr('سعر حر', 'Prix libre'),
          tr('المزيد', 'Plus'),
          tr('كتابة الكمية', 'Saisir la quantité'),
        ]) {
          await touch(tester, find.text(label));
          await close();
        }
        await touch(tester, find.text(tr('السلع', 'Produits')));
        await touch(tester, find.text(tr('الشاشة الرئيسية', 'Écran principal')));
        await touch(tester, find.text(tr('منتج جديد', 'Nouveau produit')));
        await touch(tester, find.text(tr('سعر البيع', 'Prix de vente')));
        await touch(tester, find.text(tr('الأيقونة', 'Icône')));
        await close();
        await close();
        await touch(tester, find.text(tr('كمية', 'Stock')).first);
        await close();
        await press(tester, LogicalKeyboardKey.escape);

        await touch(tester, find.text(tr('النواقص', 'Manquants')));
        await touch(tester, find.textContaining(tr('الصلاحية (', 'Péremption (')));
        await touch(tester, find.text(tr('تاريخ جديد', 'Nouvelle date')).first);
        await close();
        await press(tester, LogicalKeyboardKey.escape);

        await touch(tester, find.text(tr('الصندوق', 'Caisse')));
        await press(tester, LogicalKeyboardKey.escape);
        await touch(tester, find.text(tr('الكريدي', 'Crédit')));
        await touch(tester, find.text('علي'));
        await close();
        await press(tester, LogicalKeyboardKey.escape);
        await touch(tester, find.text(tr('بالدين', 'À crédit')));
        await close();

        for (final label in [tr('الجرد', 'Inventaire'), tr('التحليلات', 'Statistiques'), tr('الإعدادات', 'Réglages')]) {
          await touch(tester, find.text(label));
          await type(tester, '12345');
          if (label == tr('الجرد', 'Inventaire')) {
            await touch(tester, find.text(tr('اكتب العدد', 'Écrire le nombre')).first);
            await type(tester, '3');
            await touch(tester, find.text(tr('تأكيد', 'Valider')));
            await touch(tester, find.text(tr('إنهاء الجرد', 'Terminer l’inventaire')));
            await touch(tester, find.text(tr('إنهاء الجرد', 'Terminer l’inventaire')).last);
            expect(pos.db.counts(), hasLength(1));
            await close();
          }
          if (label == tr('التحليلات', 'Statistiques')) {
            await touch(tester, find.text(tr('سجل المراقبة', 'Journal de contrôle')));
            await touch(tester, find.text(tr('كل شيء', 'Tout')));
            await press(tester, LogicalKeyboardKey.escape);
          }
          if (label == tr('الإعدادات', 'Réglages')) {
            await tester.ensureVisible(find.text(tr('مورّد جديد', 'Nouveau fournisseur')));
            await tester.pumpAndSettle();
            await touch(tester, find.text(tr('مورّد جديد', 'Nouveau fournisseur')));
            await close();
          }
          await press(tester, LogicalKeyboardKey.escape);
        }
      });
    }
  }
}
