import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../state/pos.dart';
import '../update/update_gate.dart';
import '../update/updater.dart';
import 'dialogs.dart';
import 'products.dart';
import 'widgets.dart';

class SaleScreen extends StatefulWidget {
  const SaleScreen(this.pos, {super.key, this.updater});
  final Pos pos;
  final Updater? updater;

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  static const _pageSize = 15;
  Category tab = pinnedTab;
  int page = 0;
  final _selectedKey = GlobalKey();

  Pos get pos => widget.pos;

  @override
  void initState() {
    super.initState();
    pos.addListener(_showSelected);
    _showSelected();
  }

  @override
  void dispose() {
    pos.removeListener(_showSelected);
    super.dispose();
  }

  void _showSelected() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final c = _selectedKey.currentContext;
    if (c != null) {
      Scrollable.ensureVisible(
        c,
        duration: const Duration(milliseconds: 150),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    }
  });

  Future<void> _pick(Product p) async {
    if (!p.byWeight) return pos.add(CartLine.of(p, 1));
    final kg = await askWeight(context, CartLine.of(p, 0));
    if (kg != null) pos.add(CartLine.of(p, kg));
  }

  Future<void> _scanned(String code) async {
    if (updateBlocks(pos, widget.updater)) return;
    final p = pos.byBarcode(code);
    if (p != null) return _pick(p);
    SystemSound.play(SystemSoundType.alert);
    final create = await confirm(context, 'منتج غير معروف', 'الباركود $code غير مسجّل. هل تضيفه الآن؟', 'إضافة المنتج');
    if (!create || !mounted) return;
    final saved = await editProduct(context, pos, barcode: code);
    final added = saved ? pos.byBarcode(code) : null;
    if (added != null && mounted) await _pick(added);
  }

  Future<void> _search() async {
    final p = await searchProduct(context, pos);
    if (p != null && mounted) await _pick(p);
  }

  Future<void> _freePrice() async {
    final price = await askNumber(context, title: 'سعر حر', label: 'الثمن (دج)', action: 'أضف إلى الفاتورة');
    if (price != null) pos.add(CartLine(name: 'سلعة بسعر حر', price: price, qty: 1));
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
      label: 'الكمية',
      action: 'تأكيد الكمية',
      unitPrice: line.price,
      leading: ArtBox(line.art, line.category),
    );
    if (n != null) pos.setQty(n.toDouble());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: Stack(
      fit: StackFit.expand,
      children: [
        BarcodeListener(
          onCode: _scanned,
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
      padding: const EdgeInsets.only(bottom: 6),
      child: Tap(
        onTap: onTap,
        child: Stack(
          children: [
            Container(
              height: 82,
              width: double.infinity,
              decoration: BoxDecoration(color: on ? C.bg : null, borderRadius: BorderRadius.circular(18)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 30, color: on ? C.ink : C.dockInk),
                  Text(label, style: ts(14, color: on ? C.ink : C.dockInk)),
                ],
              ),
            ),
            if (badge > 0)
              Positioned(
                left: 10,
                top: 6,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  height: 24,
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
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: const BoxDecoration(
              color: C.accent,
              borderRadius: BorderRadiusDirectional.only(
                topStart: Radius.circular(20),
                topEnd: Radius.circular(20),
                bottomStart: Radius.circular(20),
                bottomEnd: Radius.circular(4),
              ),
            ),
            child: const Icon(Icons.shopping_bag_outlined, size: 32, color: C.accentInk),
          ),
          item('البيع', Icons.shopping_cart_outlined, () => setState(() => tab = pinnedTab), on: true),
          item('بحث', Icons.search, _search),
          item('سعر حر', Icons.sell_outlined, _freePrice),
          item('المعلّقة', Icons.pause_circle_outline, () => showHeld(context, pos), badge: pos.held.length),
          item('السلع', Icons.inventory_2_outlined, () => openProducts(context, pos)),
          item('المزيد', Icons.menu, () => showMore(context, pos, widget.updater)),
          const Spacer(),
          _Clock(pos.now),
        ],
      ),
    );
  }

  Widget _main() {
    final list = tab == pinnedTab
        ? pos.pinned
        : [
            for (final p in pos.products)
              if (p.category == tab.id) p,
          ];
    final pages = list.isEmpty ? 1 : (list.length / _pageSize).ceil();
    final current = page % pages;
    final shown = list.skip(current * _pageSize).take(_pageSize).toList();
    final cells = <Widget>[
      for (final p in shown) _tile(p),
      if (pages > 1)
        _extraCell(Icons.chevron_left, 'التالي ${current + 1}/$pages', () => setState(() => page = current + 1))
      else if (tab == pinnedTab)
        _extraCell(Icons.add, 'تثبيت منتج', () => openProducts(context, pos))
      else
        _extraCell(Icons.add, 'منتج جديد', () => editProduct(context, pos, category: tab.id)),
    ];
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          _lastBar(),
          const SizedBox(height: 12),
          SizedBox(
            height: 76,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, c) in [pinnedTab, ...categories].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: _aisle(c)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Column(
              children: [
                for (var r = 0; r < 4; r++) ...[
                  if (r > 0) const SizedBox(height: 10),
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

  Widget _aisle(Category c) {
    final on = c == tab;
    return Tap(
      onTap: () => setState(() {
        tab = c;
        page = 0;
      }),
      child: Container(
        decoration: cardBox(color: on ? C.brand : C.card, radius: 18),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(c.name, maxLines: 1, style: ts(16, color: on ? Colors.white : C.ink)),
            const SizedBox(height: 3),
            Container(
              width: on ? 48 : 28,
              height: 5,
              decoration: BoxDecoration(color: on ? C.accent : c.color, borderRadius: BorderRadius.circular(3)),
            ),
          ],
        ),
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
            padding: const EdgeInsets.fromLTRB(5, 5, 5, 0),
            decoration: cardBox(raised: true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsetsDirectional.only(start: 8, top: 4, bottom: 4),
                    decoration: BoxDecoration(
                      color: categoryOf(p.category).tint,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: FittedBox(child: ProductArt(p.art, size: 66)),
                  ),
                ),
                SizedBox(
                  height: 34,
                  child: Center(
                    child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(16)),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            top: 12,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 2, 12, 2),
              decoration: const BoxDecoration(
                color: C.tag,
                borderRadius: BorderRadius.horizontal(right: Radius.circular(12)),
                boxShadow: [BoxShadow(color: Color(0x1F000000), offset: Offset(2, 2))],
              ),
              child: Column(
                children: [
                  Text(
                    money(p.price),
                    style: ts(21, w: FontWeight.w800, color: C.accentInk, height: 1.25),
                  ),
                  Text(p.byWeight ? 'دج / كغ' : 'دج', style: ts(11, color: C.accentInk, height: 1.2)),
                ],
              ),
            ),
          ),
          if (inCart > 0)
            Positioned(
              right: -5,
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
      title = '${l.name}  ${l.byWeight ? '${kilos(l.qty)} كغ' : '× ${money(l.qty)}'}';
    } else {
      title = paid != null ? 'تم البيع، امسح منتج الزبون التالي' : 'مرحباً، امسح أول منتج';
    }
    return Container(
      height: 96,
      padding: const EdgeInsets.all(10),
      decoration: cardBox(radius: 22),
      child: Row(
        children: [
          if (l != null) ArtBox(l.art, l.category, size: 74) else const SizedBox(width: 8),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  l != null ? '▮▯▮▮▯▮  آخر منتج · الماسح جاهز' : '▮▯▮▮▯▮  الماسح جاهز',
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
                  Text('دج', style: ts(16, color: C.card)),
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
        padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                clipBehavior: Clip.antiAlias,
                decoration: const BoxDecoration(
                  color: C.paper,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
                  boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: paid != null && empty
                      ? _paidSlip(paid)
                      : Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                              child: Row(
                                children: [
                                  Text('الفاتورة', style: ts(20, w: FontWeight.w800)),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: C.paperLine,
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    child: Text('عدد الأصناف: ${pos.cart.length}', style: ts(13)),
                                  ),
                                ],
                              ),
                            ),
                            const CustomPaint(size: Size(double.infinity, 2), painter: _Dashes()),
                            Expanded(
                              child: empty
                                  ? Center(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.qr_code_scanner, size: 64, color: C.line),
                                          Text(
                                            'الفاتورة فارغة\nامسح الباركود أو اضغط على منتج',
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
                          ],
                        ),
                ),
              ),
            ),
            const CustomPaint(size: Size(double.infinity, 10), painter: _TornEdge()),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Btn(label: 'تعليق', icon: Icons.pause, height: 58, size: 17, onTap: empty ? null : pos.hold),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Btn(
                    label: 'إلغاء الفاتورة',
                    icon: Icons.delete_outline,
                    fg: C.red,
                    height: 58,
                    size: 17,
                    onTap: empty
                        ? null
                        : () async {
                            if (await confirm(
                              context,
                              'إلغاء الفاتورة؟',
                              'ستُمسح كل المنتجات منها.',
                              'إلغاء الفاتورة',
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

  Widget _paidSlip(Sale sale) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Spacer(),
        const Icon(Icons.check_circle, size: 84, color: C.brand),
        Text('تم البيع · فاتورة ${sale.number}', textAlign: TextAlign.center, style: ts(20)),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: C.tag, borderRadius: BorderRadius.circular(22)),
          child: Column(
            children: [
              Text('المجموع', style: ts(18, color: C.accentInk)),
              FittedBox(
                child: Text(
                  '${money(sale.total)} دج',
                  style: ts(66, w: FontWeight.w800, color: C.accentInk),
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        Btn(label: 'تراجع عن البيع', icon: Icons.undo, height: 68, onTap: pos.undoPay),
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
                          '${l.byWeight ? '${kilos(l.qty)} كغ' : money(l.qty)} × ${money(l.price)} دج',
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
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Row(
                children: [
                  if (l.byWeight)
                    Expanded(
                      child: _edit(label: 'تغيير الوزن', onTap: _editQty),
                    )
                  else ...[
                    _edit(icon: Icons.add, width: 66, onTap: () => pos.setQty(l.qty + 1)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _edit(label: 'كتابة الكمية', onTap: _editQty),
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
                'الدفع',
                style: ts(30, w: FontWeight.w800, color: C.accentInk),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  '${money(pos.total)} دج',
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
  static const _days = ['الإثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة', 'السبت', 'الأحد'];
  static const _months = [
    'جانفي', 'فيفري', 'مارس', 'أفريل', 'ماي', 'جوان', 'جويلية', 'أوت', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر', //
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

class _Dashes extends CustomPainter {
  const _Dashes();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFD9D6C9)
      ..strokeWidth = 2;
    for (var x = 0.0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 1), Offset(x + 6, 1), p);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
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
