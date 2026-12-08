import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../state/pos.dart';
import '../update/update_gate.dart';
import '../update/updater.dart';
import '../devices/receipt.dart';
import 'analytics.dart';
import 'count.dart';
import 'dialogs.dart';
import 'credit.dart';
import 'cash.dart';
import 'forms.dart';
import 'low_stock.dart';
import 'pin.dart';
import 'products.dart';
import 'settings.dart';
import 'widgets.dart';
import '../core/i18n.dart';

class SaleScreen extends StatefulWidget {
  const SaleScreen(this.pos, {super.key, this.updater});
  final Pos pos;
  final Updater? updater;

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  /// Four columns by five rows, one cell kept for "more".
  static const _pageSize = 19;
  int page = 0;
  final _selectedKey = GlobalKey();

  Pos get pos => widget.pos;

  @override
  void initState() {
    super.initState();
    pos.addListener(_onChange);
    _onChange();
  }

  @override
  void dispose() {
    pos.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final problem = pos.printError;
    if (problem != null) {
      pos.printError = null;
      toast(context, problem, error: true);
    }
    final c = _selectedKey.currentContext;
    if (c != null) {
      Scrollable.ensureVisible(
        c,
        duration: const Duration(milliseconds: 150),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    }
  });

  /// Puts a product in the bill; when none is left, asks for the new goods first.
  Future<void> _pick(Product p) async {
    var product = p;
    if (pos.soldOut(product)) {
      pos.sounds.error();
      final restocked = await restockProduct(context, pos, product);
      if (restocked == null || !mounted) return;
      product = restocked;
    }
    final left = product.daysLeft(pos.now());
    if (left != null && left < 0 && mounted) {
      pos.sounds.error();
      toast(
        context,
        tr(
          'انتهت صلاحية ${product.name} يوم ${dateText(product.expiry)}',
          '${product.name} est périmé depuis le ${dateText(product.expiry)}',
        ),
        error: true,
      );
    }
    if (product.byWeight) {
      final kg = await askWeight(context, CartLine.of(product, 0));
      if (kg == null) return;
      pos.add(CartLine.of(product, kg));
    } else {
      pos.add(CartLine.of(product, 1));
    }
    pos.sounds.scanned();
  }

  Future<void> _scanned(String code) async {
    if (updateBlocks(pos, widget.updater)) return;
    final p = pos.byBarcode(code);
    if (p != null) return _pick(p);
    pos.sounds.error();
    final saved = await editProduct(context, pos, barcode: code);
    if (saved != null && mounted) await _pick(saved);
  }

  /// Keyboard: Enter pays (and prints), + and - change the quantity, Delete
  /// removes the line, arrows choose it, Tab changes customer, F1 to F4 below.
  void _press(PhysicalKeyboardKey key) {
    if (updateBlocks(pos, widget.updater)) return;
    final line = pos.current;
    if (key == PhysicalKeyboardKey.f1) {
      _search();
    } else if (key == PhysicalKeyboardKey.f2) {
      pos.newCustomer();
    } else if (key == PhysicalKeyboardKey.f3) {
      _freePrice();
    } else if (key == PhysicalKeyboardKey.tab) {
      if (pos.bills.length > 1) pos.switchTo((pos.active + 1) % pos.bills.length);
    } else if (line == null) {
      return;
    } else if (key == PhysicalKeyboardKey.f4 || key == PhysicalKeyboardKey.numpadMultiply) {
      _editQty();
    } else if (key == PhysicalKeyboardKey.delete || key == PhysicalKeyboardKey.backspace) {
      pos.removeSelected();
    } else if (key == PhysicalKeyboardKey.arrowUp) {
      if (pos.selected > 0) pos.select(pos.selected - 1);
    } else if (key == PhysicalKeyboardKey.arrowDown) {
      if (pos.selected < pos.cart.length - 1) pos.select(pos.selected + 1);
    } else if (!line.byWeight && (key == PhysicalKeyboardKey.numpadAdd || key == PhysicalKeyboardKey.equal)) {
      pos.setQty(line.qty + 1);
    } else if (!line.byWeight && (key == PhysicalKeyboardKey.numpadSubtract || key == PhysicalKeyboardKey.minus)) {
      pos.setQty(line.qty - 1);
    }
  }

  Future<void> _onCredit() async {
    final c = await pickCustomer(context, pos, pos.total);
    if (c != null && mounted) pos.pay(on: c);
  }

  Future<void> _search() async {
    final p = await searchProduct(context, pos);
    if (p != null && mounted) await _pick(p);
  }

  Future<void> _freePrice() async {
    final price = await askNumber(
      context,
      title: tr('سعر حر', 'Prix libre'),
      label: tr('الثمن (دج)', 'Prix (DA)'),
      action: tr('أضف إلى الفاتورة', 'Ajouter au ticket'),
    );
    if (price != null) pos.add(CartLine(name: tr('سلعة بسعر حر', 'Article à prix libre'), price: price, qty: 1));
  }

  Future<void> _editQty() async {
    final line = pos.current!;
    if (line.byWeight) {
      final kg = await askWeight(context, line, initial: line.qty);
      if (kg != null) pos.setQty(kg);
      return;
    }
    final n = await askNumber(
      context,
      title: line.name,
      label: tr('الكمية', 'Quantité'),
      action: tr('تأكيد الكمية', 'Valider la quantité'),
      unitPrice: line.price,
      leading: ArtBox(line.art),
    );
    if (n != null) pos.setQty(n.toDouble());
  }

  Future<void> _ownerPage(String reason, Widget Function() page) async {
    if (!await requireOwner(context, pos, reason) || !mounted) return;
    await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => page()));
  }

  Future<void> _page(Widget page) => Navigator.push<void>(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: Stack(
      fit: StackFit.expand,
      children: [
        BarcodeListener(
          home: true,
          onCode: _scanned,
          onEnter: () {
            if (!updateBlocks(pos, widget.updater)) pos.pay();
          },
          onPress: _press,
          child: ListenableBuilder(
            listenable: pos,
            builder: (context, _) => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _dock(),
                Expanded(child: _main()),
                _receipt(),
              ],
            ),
          ),
        ),
        if (widget.updater != null) UpdateGate(pos, widget.updater!),
      ],
    ),
  );

  Widget _dock() {
    Widget item(String label, IconData icon, VoidCallback onTap, {bool on = false, int badge = 0}) => Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Tap(
        onTap: onTap,
        child: Stack(
          children: [
            Container(
              height: 53,
              width: double.infinity,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: on ? C.bg : null, borderRadius: BorderRadius.circular(16)),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  children: [
                    Icon(icon, size: 24, color: on ? C.ink : C.dockInk),
                    Text(label, style: ts(12.5, color: on ? C.ink : C.dockInk, height: 1.3)),
                  ],
                ),
              ),
            ),
            if (badge > 0)
              PositionedDirectional(
                end: 8,
                top: 4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: C.accent, borderRadius: BorderRadius.circular(12)),
                  child: Text('$badge', style: ts(13, color: C.accentInk, height: 1)),
                ),
              ),
          ],
        ),
      ),
    );
    return Container(
      width: 100,
      color: C.dock,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 8, 6),
      child: Column(
        children: [
          item(tr('البيع', 'Vente'), Icons.shopping_cart_outlined, () => setState(() => page = 0), on: true),
          item(tr('بحث', 'Rechercher'), Icons.search, _search),
          item(tr('سعر حر', 'Prix libre'), Icons.sell_outlined, _freePrice),
          item(tr('السلع', 'Produits'), Icons.inventory_2_outlined, () => openProducts(context, pos)),
          item(
            tr('النواقص', 'Manquants'),
            Icons.production_quantity_limits,
            () => _page(LowStockScreen(pos)),
            badge: pos.lowStock(pos.number('lowLimit', 10)).length + pos.expiring(pos.number('expiryDays', 7)).length,
          ),
          item(tr('الصندوق', 'Caisse'), Icons.point_of_sale_outlined, () => _page(CashScreen(pos))),
          item(tr('الكريدي', 'Crédit'), Icons.menu_book_outlined, () => _page(CreditScreen(pos))),
          item(
            tr('الجرد', 'Inventaire'),
            Icons.fact_check_outlined,
            () => _ownerPage(tr('الجرد للمالك فقط', 'Inventaire : propriétaire seulement'), () => CountScreen(pos)),
          ),
          item(
            tr('التحليلات', 'Statistiques'),
            Icons.lock_outline,
            () => _ownerPage(
              tr('التحليلات للمالك فقط', 'Statistiques : propriétaire seulement'),
              () => AnalyticsScreen(pos),
            ),
          ),
          item(
            tr('الإعدادات', 'Réglages'),
            Icons.settings_outlined,
            () => _ownerPage(
              tr('الإعدادات للمالك فقط', 'Réglages : propriétaire seulement'),
              () => SettingsScreen(pos, updater: widget.updater),
            ),
          ),
          item(tr('المزيد', 'Plus'), Icons.menu, () => showMore(context, pos, widget.updater)),
          const Spacer(),
          _Clock(pos.now),
        ],
      ),
    );
  }

  Widget _main() {
    final list = pos.pinned;
    final pages = list.isEmpty ? 1 : (list.length / _pageSize).ceil();
    final current = page % pages;
    final shown = list.skip(current * _pageSize).take(_pageSize).toList();
    final cells = <Widget>[
      for (final p in shown) _tile(p),
      if (pages > 1)
        _extraCell(
          Icons.chevron_left,
          tr('التالي ${current + 1}/$pages', 'Suivant ${current + 1}/$pages'),
          () => setState(() => page = current + 1),
        )
      else
        _extraCell(Icons.add, tr('منتج جديد', 'Nouveau produit'), () => editProduct(context, pos)),
    ];
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          _lastBar(),
          const SizedBox(height: 12),
          Expanded(
            child: Column(
              children: [
                for (var r = 0; r < 5; r++) ...[
                  if (r > 0) const SizedBox(height: 8),
                  Expanded(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var c = 0; c < 4; c++) ...[
                          if (c > 0) const SizedBox(width: 10),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: r * 4 + c < cells.length ? cells[r * 4 + c] : const SizedBox(),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _extraCell(IconData icon, String label, VoidCallback onTap) => Tap(
    onTap: onTap,
    child: CustomPaint(
      painter: _DashedBorder(),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 34, color: C.muted),
            Text(label, style: ts(15, color: C.muted)),
          ],
        ),
      ),
    ),
  );

  Widget _tile(Product p) {
    var inCart = 0.0;
    for (final l in pos.cart) {
      if (l.productId == p.id) inCart += l.qty;
    }
    return Tap(
      onTap: () => _pick(p),
      child: Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          Container(
            padding: const EdgeInsetsDirectional.fromSTEB(5, 5, 5, 0),
            decoration: cardBox(raised: true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsetsDirectional.only(start: 8, top: 4, bottom: 4),
                    decoration: BoxDecoration(color: tintOf(p.art), borderRadius: BorderRadius.circular(15)),
                    child: FittedBox(child: ProductArt(p.art, size: 66)),
                  ),
                ),
                SizedBox(
                  height: 30,
                  child: Center(
                    child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16)),
                  ),
                ),
              ],
            ),
          ),
          PositionedDirectional(
            end: 0,
            top: 12,
            child: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(12, 2, 10, 2),
              decoration: const BoxDecoration(
                color: C.tag,
                borderRadius: BorderRadiusDirectional.horizontal(start: Radius.circular(12)),
                boxShadow: [BoxShadow(color: Color(0x1F000000), offset: Offset(2, 2))],
              ),
              child: Column(
                children: [
                  Text(
                    money(p.price),
                    style: ts(21, w: FontWeight.w800, color: C.accentInk, height: 1.25),
                  ),
                  Text(
                    p.byWeight ? tr('دج / كغ', 'DA / kg') : tr('دج', 'DA'),
                    style: ts(11, color: C.accentInk, height: 1.2),
                  ),
                ],
              ),
            ),
          ),
          if (p.stock != null && p.stock! <= 5)
            PositionedDirectional(
              start: 10,
              bottom: 34,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  p.stock! <= 0
                      ? tr('نفد', 'Épuisé')
                      : tr('بقي ${qtyText(p.stock!, p.byWeight)}', 'Reste ${qtyText(p.stock!, p.byWeight)}'),
                  style: ts(11, color: Colors.white),
                ),
              ),
            ),
          if (inCart > 0)
            PositionedDirectional(
              start: -5,
              top: -6,
              child: Container(
                constraints: const BoxConstraints(minWidth: 30),
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 5),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: C.brand,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: C.bg, width: 3),
                ),
                child: p.byWeight
                    ? const Icon(Icons.check, size: 15, color: Colors.white)
                    : Text(money(inCart), style: ts(13, color: Colors.white, height: 1)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _lastBar() {
    final l = pos.current;
    final paid = pos.paid;
    final String title;
    if (l != null) {
      title = tr(
        '${l.name}  ${l.byWeight ? '${kilos(l.qty)} كغ' : '× ${money(l.qty)}'}',
        '${l.name}  ${l.byWeight ? '${kilos(l.qty)} kg' : '× ${money(l.qty)}'}',
      );
    } else {
      title = paid != null
          ? tr('تم البيع، امسح منتج الزبون التالي', 'Vendu, scannez le produit du client suivant')
          : tr('مرحباً، امسح أول منتج', 'Bonjour, scannez le premier produit');
    }
    return Container(
      height: 96,
      padding: const EdgeInsets.all(10),
      decoration: cardBox(radius: 22),
      child: Row(
        children: [
          if (l != null && l.art.isNotEmpty) ArtBox(l.art, size: 74) else const SizedBox(width: 8),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  l != null
                      ? tr('▮▯▮▮▯▮  آخر منتج · الماسح جاهز', '▮▯▮▮▯▮  Dernier produit · scanner prêt')
                      : tr('▮▯▮▮▯▮  الماسح جاهز', '▮▯▮▮▯▮  Scanner prêt'),
                  style: ts(12, color: C.muted),
                ),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(23, w: FontWeight.w800),
                ),
              ],
            ),
          ),
          if (l != null)
            Container(
              height: 74,
              padding: const EdgeInsets.symmetric(horizontal: 22),
              decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(16)),
              child: Row(
                children: [
                  Text(
                    money(l.total),
                    style: ts(34, w: FontWeight.w800, color: C.card),
                  ),
                  const SizedBox(width: 8),
                  Text(tr('دج', 'DA'), style: ts(16, color: C.card)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _receipt() {
    final paid = pos.paid;
    final empty = pos.cart.isEmpty;
    return SizedBox(
      width: 440,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(0, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _customers(),
            Expanded(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: const BoxDecoration(
                  color: C.paper,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                  boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: paid != null && empty
                      ? _paidSlip(paid)
                      : empty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.qr_code_scanner, size: 64, color: C.line),
                              Text(
                                tr(
                                  'الفاتورة فارغة\nامسح الباركود أو اضغط على منتج',
                                  'Le ticket est vide\nScannez le code-barres ou touchez un produit',
                                ),
                                textAlign: TextAlign.center,
                                style: ts(17, color: C.muted, height: 1.8),
                              ),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          child: Column(children: [for (var i = 0; i < pos.cart.length; i++) _line(i)]),
                        ),
                ),
              ),
            ),
            const CustomPaint(size: Size(double.infinity, 10), painter: _TornEdge()),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Btn(
                    label: tr('زبون آخر', 'Client'),
                    icon: Icons.person_add_alt_1,
                    height: 62,
                    size: 17,
                    color: C.brand,
                    border: C.brand,
                    fg: Colors.white,
                    onTap: !empty && pos.bills.length < Pos.maxBills ? pos.newCustomer : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Btn(
                    label: tr('بالدين', 'À crédit'),
                    icon: Icons.menu_book_outlined,
                    height: 62,
                    size: 17,
                    onTap: empty ? null : _onCredit,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Btn(
                    label: tr('إلغاء', 'Annuler'),
                    icon: Icons.delete_outline,
                    fg: C.red,
                    height: 62,
                    size: 17,
                    onTap: empty && pos.bills.length == 1
                        ? null
                        : () async {
                            if (empty ||
                                await confirm(
                                  context,
                                  tr('إلغاء الفاتورة؟', 'Annuler le ticket ?'),
                                  tr('ستُمسح كل المنتجات منها.', 'Tous ses produits seront effacés.'),
                                  tr('إلغاء الفاتورة', 'Annuler le ticket'),
                                )) {
                              pos.clear();
                            }
                          },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _payButton(),
          ],
        ),
      ),
    );
  }

  /// One tab per waiting customer, shown once there is more than one.
  Widget _customers() {
    if (pos.bills.length == 1) return const SizedBox.shrink();
    return Container(
      height: 62,
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, b) in pos.bills.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: Tap(
                onTap: () => pos.switchTo(i),
                child: Container(
                  key: ValueKey('customer ${b.number}'),
                  decoration: cardBox(color: i == pos.active ? C.dock : C.card, radius: 14),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            tr('زبون ${b.number}', 'Client ${b.number}'),
                            style: ts(14, color: i == pos.active ? C.dockInk : C.muted),
                          ),
                          Text(
                            money(b.total),
                            style: ts(18, w: FontWeight.w800, color: i == pos.active ? Colors.white : C.ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _paidSlip(Sale sale) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        const Icon(Icons.check_circle, size: 84, color: C.brand),
        Text(
          sale.customerId == null
              ? tr('تم البيع · فاتورة ${sale.number}', 'Vendu · ticket ${sale.number}')
              : tr(
                  'بالدين على ${pos.customer(sale.customerId)?.name ?? ''} · فاتورة ${sale.number}',
                  'À crédit pour ${pos.customer(sale.customerId)?.name ?? ''} · ticket ${sale.number}',
                ),
          textAlign: TextAlign.center,
          maxLines: 2,
          style: ts(20, color: sale.customerId == null ? C.ink : C.red),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: C.tag, borderRadius: BorderRadius.circular(22)),
          child: Column(
            children: [
              Text(tr('المجموع', 'Total'), style: ts(18, color: C.accentInk)),
              FittedBox(
                child: Text(
                  tr('${money(sale.total)} دج', '${money(sale.total)} DA'),
                  style: ts(66, w: FontWeight.w800, color: C.accentInk),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Row(
          children: [
            Expanded(
              child: Btn(
                label: tr('طباعة', 'Imprimer'),
                icon: Icons.print_outlined,
                height: 68,
                onTap: () async {
                  final ok = await pos.printDoc(pos.receiptFor(sale, pos.db.saleLines(sale.id)));
                  if (!ok && mounted) {
                    toast(context, pos.printError ?? tr('تعذّرت الطباعة', 'Impression impossible'), error: true);
                  }
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Btn(
                label: tr('تراجع', 'Annuler la vente'),
                icon: Icons.undo,
                height: 68,
                onTap: () async {
                  if (await requireOwner(
                    context,
                    pos,
                    tr('التراجع عن البيع للمالك فقط', 'Annuler une vente : propriétaire seulement'),
                  )) {
                    pos.undoPay();
                  }
                },
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _line(int i) {
    final l = pos.cart[i];
    final on = i == pos.selected;
    return Container(
      key: on ? _selectedKey : null,
      decoration: BoxDecoration(
        color: on ? C.selected : null,
        border: const Border(bottom: BorderSide(color: C.paperLine)),
      ),
      child: Column(
        children: [
          Tap(
            onTap: () => pos.select(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? C.brand : C.paperLine,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: l.byWeight
                        ? Icon(Icons.scale_outlined, size: 24, color: on ? Colors.white : C.ink)
                        : FittedBox(
                            child: Text(
                              money(l.qty),
                              style: ts(19, w: FontWeight.w800, color: on ? Colors.white : C.ink),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17)),
                        Text(
                          tr(
                            '${l.byWeight ? '${kilos(l.qty)} كغ' : money(l.qty)} × ${money(l.price)} دج',
                            '${l.byWeight ? '${kilos(l.qty)} kg' : money(l.qty)} × ${money(l.price)} DA',
                          ),
                          style: ts(13, w: FontWeight.w500, color: C.muted),
                        ),
                      ],
                    ),
                  ),
                  Text(money(l.total), style: ts(21, w: FontWeight.w800)),
                ],
              ),
            ),
          ),
          if (on)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 14, 10),
              child: Row(
                children: [
                  if (l.byWeight)
                    Expanded(
                      child: _edit(label: tr('تغيير الوزن', 'Changer le poids'), onTap: _editQty),
                    )
                  else ...[
                    _edit(icon: Icons.add, width: 66, onTap: () => pos.setQty(l.qty + 1)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _edit(label: tr('كتابة الكمية', 'Saisir la quantité'), onTap: _editQty),
                    ),
                    const SizedBox(width: 8),
                    _edit(icon: Icons.remove, width: 66, onTap: () => pos.setQty(l.qty - 1)),
                  ],
                  const SizedBox(width: 8),
                  _edit(icon: Icons.delete_outline, width: 76, color: C.red, onTap: pos.removeSelected),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _edit({
    String? label,
    IconData? icon,
    double? width,
    Color color = const Color(0xFF20211D),
    required VoidCallback onTap,
  }) => Tap(
    onTap: onTap,
    child: Container(
      width: width,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 2),
        boxShadow: [BoxShadow(color: color, offset: const Offset(0, 3))],
      ),
      child: icon != null ? Icon(icon, size: 30, color: color) : Text(label!, style: ts(17, color: color)),
    ),
  );

  Widget _payButton() {
    final on = pos.cart.isNotEmpty;
    return Tap(
      onTap: on ? pos.pay : null,
      child: Container(
        key: const ValueKey('pay'),
        height: 108,
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsetsDirectional.only(start: 12, end: 22),
        decoration: BoxDecoration(
          color: on ? C.accent : C.line,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: on ? C.accentShade : const Color(0xFFCBC5B4), offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            Container(
              height: 84,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: const Color(0x22000000), borderRadius: BorderRadius.circular(18)),
              child: Text(
                tr('الدفع', 'Payer'),
                style: ts(30, w: FontWeight.w800, color: C.accentInk),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  tr('${money(pos.total)} دج', '${money(pos.total)} DA'),
                  style: ts(46, w: FontWeight.w800, color: C.accentInk),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Clock extends StatefulWidget {
  const _Clock(this.now);
  final DateTime Function() now;

  @override
  State<_Clock> createState() => _ClockState();
}

class _ClockState extends State<_Clock> {
  static List<String> get _days => [
    tr('الإثنين', 'Lundi'),
    tr('الثلاثاء', 'Mardi'),
    tr('الأربعاء', 'Mercredi'),
    tr('الخميس', 'Jeudi'),
    tr('الجمعة', 'Vendredi'),
    tr('السبت', 'Samedi'),
    tr('الأحد', 'Dimanche'),
  ];
  static List<String> get _months => [
    tr('جانفي', 'janvier'),
    tr('فيفري', 'février'),
    tr('مارس', 'mars'),
    tr('أفريل', 'avril'),
    tr('ماي', 'mai'),
    tr('جوان', 'juin'),
    tr('جويلية', 'juillet'),
    tr('أوت', 'août'),
    tr('سبتمبر', 'septembre'),
    tr('أكتوبر', 'octobre'),
    tr('نوفمبر', 'novembre'),
    tr('ديسمبر', 'décembre'), //
  ];
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.now();
    return Column(
      children: [
        Text(
          clockText(t),
          style: ts(20, w: FontWeight.w800, color: Colors.white),
        ),
        Text(
          '${_days[t.weekday - 1]}\n${t.day} ${_months[t.month - 1]}',
          textAlign: TextAlign.center,
          style: ts(12, w: FontWeight.w500, color: C.dockInk),
        ),
      ],
    );
  }
}

class _TornEdge extends CustomPainter {
  const _TornEdge();

  @override
  void paint(Canvas canvas, Size size) {
    const n = 31;
    final w = size.width / n;
    final path = Path()..moveTo(0, 0);
    for (var i = 0; i < n; i++) {
      path
        ..lineTo(i * w + w / 2, size.height)
        ..lineTo((i + 1) * w, 0);
    }
    canvas.drawPath(path..close(), Paint()..color = C.paper);
  }

  @override
  bool shouldRepaint(_TornEdge old) => false;
}

class _DashedBorder extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFCFC9B8)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(1.5), const Radius.circular(20)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 15) {
        canvas.drawPath(m.extractPath(d, d + 8), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorder old) => false;
}
