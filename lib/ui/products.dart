import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../devices/receipt.dart';
import '../state/pos.dart';
import 'dialogs.dart';
import 'forms.dart';
import 'gallery.dart';
import 'widgets.dart';
import '../core/i18n.dart';

Future<void> openProducts(BuildContext context, Pos pos) =>
    Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ProductsScreen(pos)));

/// A name search box opened over a list page.
Future<void> typeQuery(BuildContext context, TextEditingController query, VoidCallback changed) => showModal<void>(
  context,
  width: 1000,
  height: 520,
  child: Column(
    children: [
      Builder(
        builder: (context) => Row(
          children: [
            Expanded(
              child: TextBox(controller: query, hint: tr('اسم المنتج', 'Nom du produit'), onChanged: changed),
            ),
            const SizedBox(width: 12),
            Btn(
              label: tr('تم', 'OK'),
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
        child: ArabicKeyboard(controller: query, onChanged: changed),
      ),
    ],
  ),
);

class Choice extends StatelessWidget {
  const Choice(this.label, this.on, this.onTap, {super.key, this.width = 170});
  final String label;
  final bool on;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) => Btn(
    label: label,
    width: width,
    height: 58,
    size: 17,
    color: on ? C.brand : C.card,
    fg: on ? Colors.white : C.ink,
    onTap: onTap,
  );
}

class ProductsScreen extends StatefulWidget {
  const ProductsScreen(this.pos, {super.key});
  final Pos pos;

  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final query = TextEditingController();
  bool homeOnly = false;

  Pos get pos => widget.pos;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> _scanned(String code) async {
    query.clear();
    final p = pos.byBarcode(code);
    if (p == null) {
      await editProduct(context, pos, barcode: code);
    } else {
      await restockProduct(context, pos, p);
    }
  }

  /// Putting a product on the home screen starts by choosing its icon.
  Future<void> _togglePin(Product p) async {
    var art = p.art;
    if (!p.pinned) {
      final chosen = await pickIcon(context, art);
      if (chosen == null) return;
      art = chosen;
    }
    pos.saveProduct(p.copyWith(art: art, pinned: !p.pinned, pinOrder: p.pinned ? 0 : pos.nextPinOrder));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: BarcodeListener(
      onCode: _scanned,
      child: ListenableBuilder(
        listenable: pos,
        builder: (context, _) {
          final q = query.text.trim();
          final list = [
            for (final p in homeOnly ? pos.pinned : pos.products)
              if (matchesQuery(p, q)) p,
          ];
          return Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageHeader(
                  tr('السلع (${pos.products.length})', 'Produits (${pos.products.length})'),
                  actions: [
                    Btn(
                      label: q.isEmpty ? tr('بحث بالاسم', 'Rechercher par nom') : q,
                      icon: Icons.search,
                      width: 240,
                      onTap: () => typeQuery(context, query, () => setState(() {})),
                    ),
                    if (q.isNotEmpty) Btn(icon: Icons.close, width: 64, onTap: () => setState(query.clear)),
                    Btn(
                      label: tr('منتج جديد', 'Nouveau produit'),
                      icon: Icons.add,
                      width: 190,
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
                    Choice(tr('كل السلع', 'Tous les produits'), !homeOnly, () => setState(() => homeOnly = false)),
                    const SizedBox(width: 8),
                    Choice(
                      tr('الشاشة الرئيسية', 'Écran principal'),
                      homeOnly,
                      () => setState(() => homeOnly = true),
                      width: 220,
                    ),
                    const Spacer(),
                    Text(
                      tr('امسح باركود لإضافة كمية', 'Scannez un code-barres pour ajouter du stock'),
                      style: ts(15, color: C.muted),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Expanded(
                  child: list.isEmpty
                      ? Center(
                          child: Text(tr('لا توجد منتجات هنا', 'Aucun produit ici'), style: ts(20, color: C.muted)),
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
            if (homeOnly) ArtBox(p.art, size: 62),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(19)),
                  Text(
                    tr(
                      '${p.barcode ?? 'بدون باركود'}${pos.supplier(p.supplierId) == null ? '' : ' · ${pos.supplier(p.supplierId)!.name}'}',
                      '${p.barcode ?? 'Sans code-barres'}${pos.supplier(p.supplierId) == null ? '' : ' · ${pos.supplier(p.supplierId)!.name}'}',
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: ts(13, w: FontWeight.w500, color: C.muted),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: 150,
              child: Text(
                p.stock == null
                    ? tr('كمية غير مسجّلة', 'Quantité non enregistrée')
                    : tr('الكمية: ${qtyText(p.stock!, p.byWeight)}', 'Quantité : ${qtyText(p.stock!, p.byWeight)}'),
                style: ts(15, color: p.stock != null && p.stock! <= 0 ? C.red : C.muted),
              ),
            ),
            SizedBox(
              width: 140,
              child: Text(
                tr(
                  '${money(p.price)} ${p.byWeight ? 'دج/كغ' : 'دج'}',
                  '${money(p.price)} ${p.byWeight ? 'DA/kg' : 'DA'}',
                ),
                style: ts(20, w: FontWeight.w800),
              ),
            ),
            if (homeOnly) ...[
              Btn(icon: Icons.arrow_upward, width: 60, height: 60, onTap: () => pos.movePin(p, -1)),
              const SizedBox(width: 6),
              Btn(icon: Icons.arrow_downward, width: 60, height: 60, onTap: () => pos.movePin(p, 1)),
              const SizedBox(width: 6),
            ],
            Btn(
              label: tr('كمية', 'Stock'),
              icon: Icons.add,
              width: 120,
              height: 60,
              onTap: () => restockProduct(context, pos, p),
            ),
            const SizedBox(width: 8),
            Btn(
              label: tr('الرئيسية', 'Accueil'),
              icon: p.pinned ? Icons.check_box : Icons.check_box_outline_blank,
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
