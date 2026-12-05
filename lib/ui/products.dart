import 'package:flutter/material.dart';

import '../core/art.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/pos.dart';
import 'dialogs.dart';
import 'widgets.dart';

Future<void> openProducts(BuildContext context, Pos pos) =>
    Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ProductsScreen(pos)));

/// Opens the editor; true when something was saved.
Future<bool> editProduct(BuildContext context, Pos pos, {Product? product, String? barcode, String? category}) async =>
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => ProductEditor(pos, product: product, barcode: barcode, category: category),
      ),
    ) ??
    false;

class ProductsScreen extends StatefulWidget {
  const ProductsScreen(this.pos, {super.key});
  final Pos pos;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final query = TextEditingController();
  Category? tab;

  Pos get pos => widget.pos;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> _scanned(String code) async {
    query.clear();
    await editProduct(context, pos, product: pos.byBarcode(code), barcode: code);
  }

  Future<void> _type() => showModal<void>(
    context,
    width: 1000,
    height: 520,
    child: Column(
      children: [
        Builder(
          builder: (context) => Row(
            children: [
              Expanded(
                child: TextBox(controller: query, hint: 'اسم المنتج', onChanged: () => setState(() {})),
              ),
              const SizedBox(width: 12),
              Btn(
                label: 'تم',
                width: 120,
                color: C.brand,
                border: C.brand,
                fg: Colors.white,
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ArabicKeyboard(controller: query, onChanged: () => setState(() {})),
        ),
      ],
    ),
  );

  void _togglePin(Product p) => pos.saveProduct(
    Product(
      id: p.id,
      name: p.name,
      barcode: p.barcode,
      price: p.price,
      category: p.category,
      art: p.art,
      byWeight: p.byWeight,
      pinned: !p.pinned,
      pinOrder: p.pinned ? 0 : pos.nextPinOrder,
      demo: p.demo,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: BarcodeListener(
      onCode: _scanned,
      child: ListenableBuilder(
        listenable: pos,
        builder: (context, _) {
          final base = tab == pinnedTab
              ? pos.pinned
              : [
                  for (final p in pos.products)
                    if (tab == null || p.category == tab!.id) p,
                ];
          final q = query.text.trim();
          final list = [
            for (final p in base)
              if (matchesQuery(p, q)) p,
          ];
          return Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Btn(label: 'رجوع للبيع', icon: Icons.arrow_back, width: 210, onTap: () => Navigator.pop(context)),
                    const SizedBox(width: 12),
                    Text('السلع (${pos.products.length})', style: ts(26, w: FontWeight.w800)),
                    const Spacer(),
                    Btn(label: q.isEmpty ? 'بحث بالاسم' : q, icon: Icons.search, width: 260, onTap: _type),
                    if (q.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Btn(icon: Icons.close, width: 64, onTap: () => setState(query.clear)),
                    ],
                    const SizedBox(width: 12),
                    Btn(
                      label: 'منتج جديد',
                      icon: Icons.add,
                      width: 200,
                      color: C.brand,
                      border: C.brand,
                      fg: Colors.white,
                      onTap: () => editProduct(context, pos),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    for (final (i, c) in <Category?>[null, pinnedTab, ...categories].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: Btn(
                          label: c?.name ?? 'الكل',
                          height: 58,
                          size: 17,
                          color: tab == c ? C.brand : C.card,
                          fg: tab == c ? Colors.white : C.ink,
                          onTap: () => setState(() => tab = c),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: list.isEmpty
                      ? Center(
                          child: Text('لا توجد منتجات هنا. امسح باركود لإضافة منتج.', style: ts(20, color: C.muted)),
                        )
                      : ListView.builder(
                          itemExtent: 84,
                          itemCount: list.length,
                          itemBuilder: (context, i) => _row(list[i]),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _row(Product p) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Tap(
      onTap: () => editProduct(context, pos, product: p),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: cardBox(radius: 18),
        child: Row(
          children: [
            ArtBox(p.art, p.category, size: 62),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(19)),
                  Text(
                    '${categoryOf(p.category).name} · ${p.barcode ?? 'بدون باركود'}',
                    style: ts(13, w: FontWeight.w500, color: C.muted),
                  ),
                ],
              ),
            ),
            Text('${money(p.price)} ${p.byWeight ? 'دج/كغ' : 'دج'}', style: ts(22, w: FontWeight.w800)),
            const SizedBox(width: 18),
            if (tab == pinnedTab) ...[
              Btn(icon: Icons.arrow_upward, width: 64, height: 60, onTap: () => pos.movePin(p, -1)),
              const SizedBox(width: 8),
              Btn(icon: Icons.arrow_downward, width: 64, height: 60, onTap: () => pos.movePin(p, 1)),
              const SizedBox(width: 8),
            ],
            Btn(
              label: p.pinned ? 'مثبّت' : 'تثبيت',
              icon: p.pinned ? Icons.star : Icons.star_border,
              width: 140,
              height: 60,
              color: p.pinned ? C.tag : C.card,
              onTap: () => _togglePin(p),
            ),
          ],
        ),
      ),
    ),
  );
}

enum _Field { name, price, barcode }

class ProductEditor extends StatefulWidget {
  const ProductEditor(this.pos, {super.key, this.product, this.barcode, this.category});
  final Pos pos;
  final Product? product;
  final String? barcode;
  final String? category;

  @override
  State<ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends State<ProductEditor> {
  late final p = widget.product;
  late final name = TextEditingController(text: p?.name ?? '');
  late String price = p == null ? '' : '${p!.price}';
  late String barcode = p?.barcode ?? widget.barcode ?? '';
  late String category = p?.category ?? widget.category ?? 'grocery';
  late String art = p?.art ?? 'box';
  late bool byWeight = p?.byWeight ?? false;
  // A product without a barcode is only reachable if it is pinned or searched.
  late bool pinned = p?.pinned ?? widget.barcode == null;
  _Field field = _Field.name;
  String? error;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _scanned(String code) {
    // The scanner also types into a focused name box; take those characters back.
    final digits = name.text;
    if (digits.toUpperCase().endsWith(code)) name.text = digits.substring(0, digits.length - code.length);
    setState(() {
      barcode = code;
      error = null;
    });
  }

  void _save() {
    final value = int.tryParse(price) ?? 0;
    if (name.text.trim().isEmpty || value <= 0) {
      setState(() => error = 'اكتب اسم المنتج وسعره');
      return;
    }
    final wasPinned = p?.pinned ?? false;
    final ok = widget.pos.saveProduct(
      Product(
        id: p?.id,
        name: name.text.trim(),
        barcode: barcode.isEmpty ? null : barcode,
        price: value,
        category: category,
        art: art,
        byWeight: byWeight,
        pinned: pinned,
        pinOrder: !pinned ? 0 : (wasPinned ? p!.pinOrder : widget.pos.nextPinOrder),
      ),
    );
    if (!ok) {
      setState(() => error = 'هذا الباركود مسجّل لمنتج آخر');
      return;
    }
    Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    if (!await confirm(context, 'حذف المنتج؟', 'المبيعات السابقة تبقى محفوظة.', 'حذف')) return;
    widget.pos.deleteProduct(p!.id!);
    if (mounted) Navigator.pop(context, false);
  }

  Widget _valueBox(_Field f, String label, String value) => Tap(
    onTap: () {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => field = f);
    },
    child: Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: field == f ? C.brand : C.line, width: field == f ? 2.5 : 1.5),
      ),
      child: Row(
        children: [
          Text(label, style: ts(15, color: C.muted)),
          const Spacer(),
          Text(value.isEmpty ? '—' : value, style: ts(22, w: FontWeight.w800)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: BarcodeListener(
      onCode: _scanned,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Btn(label: 'رجوع', icon: Icons.arrow_back, width: 150, onTap: () => Navigator.pop(context, false)),
                const SizedBox(width: 12),
                Text(p == null ? 'منتج جديد' : 'تعديل المنتج', style: ts(26, w: FontWeight.w800)),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(error ?? '', style: ts(17, color: C.red)),
                ),
                if (p != null) Btn(label: 'حذف', icon: Icons.delete_outline, fg: C.red, width: 140, onTap: _delete),
                const SizedBox(width: 12),
                Btn(
                  label: 'حفظ المنتج',
                  icon: Icons.check,
                  width: 220,
                  color: C.brand,
                  border: C.brand,
                  fg: Colors.white,
                  onTap: _save,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: TextBox(
                    controller: name,
                    hint: 'اسم المنتج',
                    onTap: () => setState(() => field = _Field.name),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(flex: 3, child: _valueBox(_Field.price, byWeight ? 'سعر الكيلو' : 'السعر', price)),
                const SizedBox(width: 10),
                Expanded(flex: 4, child: _valueBox(_Field.barcode, 'الباركود', barcode)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, c) in categories.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: Btn(
                      label: c.name,
                      height: 56,
                      size: 16,
                      color: category == c.id ? C.brand : c.tint,
                      fg: category == c.id ? Colors.white : C.ink,
                      onTap: () => setState(() => category = c.id),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 72,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final key in productArt.keys)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: Tap(
                        onTap: () => setState(() => art = key),
                        child: Container(
                          width: 72,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: categoryOf(category).tint,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: art == key ? C.ink : Colors.transparent, width: 3),
                          ),
                          child: ProductArt(key, size: 52),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Btn(
                    label: byWeight ? 'يباع بالوزن (كغ)' : 'يباع بالحبة',
                    icon: byWeight ? Icons.scale : Icons.looks_one_outlined,
                    height: 60,
                    onTap: () => setState(() => byWeight = !byWeight),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Btn(
                    label: pinned ? 'مثبّت في الشاشة الأولى' : 'غير مثبّت',
                    icon: pinned ? Icons.star : Icons.star_border,
                    color: pinned ? C.tag : C.card,
                    height: 60,
                    onTap: () => setState(() => pinned = !pinned),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: field == _Field.name
                  ? ArabicKeyboard(controller: name)
                  : Center(
                      child: SizedBox(
                        width: 460,
                        child: NumPad(
                          doubleZero: field == _Field.price,
                          onKey: (k) => setState(() {
                            error = null;
                            if (field == _Field.price) {
                              price = typeDigit(price, k);
                            } else if (k == 'C') {
                              barcode = '';
                            } else if (k == '⌫') {
                              if (barcode.isNotEmpty) barcode = barcode.substring(0, barcode.length - 1);
                            } else if (barcode.length < 20) {
                              barcode += k; // barcodes may start with zero
                            }
                          }),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
