import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supermarket_pos/app.dart';
import 'package:supermarket_pos/data/db.dart';
import 'package:supermarket_pos/data/models.dart';
import 'package:supermarket_pos/state/pos.dart';
import 'package:supermarket_pos/ui/dialogs.dart';

Future<void> loadFonts() async {
  final cairo = FontLoader('Cairo');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    cairo.addFont(rootBundle.load('assets/fonts/Cairo-$w.ttf'));
  }
  await cairo.load();
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadFonts();
  });
  late Pos pos;
  setUp(() => pos = Pos(Db.memory()));
  tearDown(() => pos.db.close());

  Product named(String n) => pos.products.firstWhere((p) => p.name == n);

  test('totals pieces and weights, and merges repeats', () {
    pos.add(CartLine.of(named('خبز'), 1));
    pos.add(CartLine.of(named('خبز'), 1));
    pos.add(CartLine.of(named('بطاطا'), 1.5));
    expect(pos.cart.length, 2);
    expect(pos.total, 30 + 128);
  });

  test('one touch payment records the sale and can be undone', () {
    pos.add(CartLine.of(named('خبز'), 2));
    pos.pay();
    expect(pos.cart, isEmpty);
    expect(pos.paid!.total, 30);
    expect(pos.db.salesSince(DateTime(2000)), (1, 30));
    pos.undoPay();
    expect(pos.total, 30);
    expect(pos.db.salesSince(DateTime(2000)), (0, 0));
  });

  test('held bills and the open bill survive a restart', () {
    pos.add(CartLine.of(named('خبز'), 1));
    pos.hold();
    pos.add(CartLine.of(named('كرواسون'), 1));
    final again = Pos(pos.db);
    expect(again.total, 40);
    again.resume(again.held.single);
    expect(again.total, 15);
    expect(again.held.single.total, 40);
  });

  test('barcodes are unique and freed by deletion', () {
    expect(pos.saveProduct(const Product(name: 'أ', price: 10, barcode: '613')), isTrue);
    expect(pos.saveProduct(const Product(name: 'ب', price: 10, barcode: '613')), isFalse);
    pos.deleteProduct(pos.byBarcode('613')!.id!);
    expect(pos.saveProduct(const Product(name: 'ب', price: 10, barcode: '613')), isTrue);
  });

  test('search ignores Arabic spelling variants', () {
    expect(matchesQuery(const Product(name: 'قهوة', price: 1), 'قهوه'), isTrue);
    expect(matchesQuery(const Product(name: 'أرز', price: 1), 'ارز'), isTrue);
  });

  Future<void> start(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PosApp(pos));
    await tester.pumpAndSettle();
  }

  Future<void> scan(WidgetTester tester, String code) async {
    for (final ch in code.split('')) {
      final d = int.parse(ch);
      await tester.sendKeyEvent(LogicalKeyboardKey(LogicalKeyboardKey.digit0.keyId + d));
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
  }

  testWidgets('scan then pay', (tester) async {
    pos.saveProduct(const Product(name: 'عصير', price: 90, barcode: '6130001'));
    await start(tester, const Size(1366, 768));
    await scan(tester, '6130001');
    await scan(tester, '6130001');
    expect(pos.total, 180);
    await tester.tap(find.byKey(const ValueKey('pay')));
    await tester.pumpAndSettle();
    expect(pos.paid!.total, 180);
    expect(find.text('تراجع عن البيع'), findsOneWidget);
  });

  testWidgets('weighed product asks for grams', (tester) async {
    await start(tester, const Size(1920, 1080));
    await tester.tap(find.text('بطاطا'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('كيلوين'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تأكيد الوزن'));
    await tester.pumpAndSettle();
    expect(pos.total, 170);
  });

  // Layout overflows fail the test, so just opening each screen checks it fits.
  for (final size in const [Size(1024, 768), Size(1366, 768), Size(1920, 1080)]) {
    testWidgets('every screen fits $size', (tester) async {
      pos.add(CartLine.of(named('خبز'), 12));
      pos.hold();
      for (final n in ['حليب كيس', 'خبز', 'قهوة 250 غ', 'كرواسون', 'بيض', 'مطلوع', 'مشروب غازي']) {
        pos.add(CartLine.of(named(n), 3));
      }
      await start(tester, size);
      for (final label in ['بحث', 'سعر حر', 'المعلّقة', 'المزيد', 'كتابة الكمية']) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('السلع'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('منتج جديد'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('السعر'));
      await tester.pumpAndSettle();
    });
  }
}
