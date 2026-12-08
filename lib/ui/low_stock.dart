import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/theme.dart';
import '../data/db.dart';
import '../data/backup.dart';
import '../data/models.dart';
import '../devices/receipt.dart';
import '../state/pos.dart';
import 'dates.dart';
import 'products.dart';
import 'widgets.dart';
import '../core/i18n.dart';

/// Products running out, with who to call. Open to everyone on purpose: a new
/// worker can order without calling the owner. Shows no prices.
class LowStockScreen extends StatefulWidget {
  const LowStockScreen(this.pos, {super.key});
  final Pos pos;

  @override
  State<LowStockScreen> createState() => _LowStockScreenState();
}

class _LowStockScreenState extends State<LowStockScreen> {
  Pos get pos => widget.pos;
  late int limit = pos.number('lowLimit', 10);

  /// Showing best-before dates instead of quantities.
  bool dates = false;
  late int days = pos.number('expiryDays', 7);

  Widget _tabs(int low, int soon) => Row(
    children: [
      Choice(tr('الكمية ($low)', 'Quantité ($low)'), !dates, () => setState(() => dates = false), width: 190),
      const SizedBox(width: 8),
      Choice(tr('الصلاحية ($soon)', 'Péremption ($soon)'), dates, () => setState(() => dates = true), width: 190),
      const SizedBox(width: 24),
      if (!dates)
        for (final n in {5, 10, pos.number('lowLimit', 10)}.toList()..sort()) ...[
          Choice(tr('أقل من $n', 'Moins de $n'), limit == n, () => setState(() => limit = n), width: 150),
          const SizedBox(width: 8),
        ]
      else
        for (final n in {0, 7, 30, pos.number('expiryDays', 7)}.toList()..sort()) ...[
          Choice(
            n == 0 ? tr('المنتهية', 'Périmés') : tr('خلال $n يوم', 'Sous $n jours'),
            days == n,
            () => setState(() => days = n),
            width: 150,
          ),
          const SizedBox(width: 8),
        ],
    ],
  );

  Widget _expiry() {
    final list = pos.expiring(days);
    final n = pos.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          tr('الصلاحية (${list.length})', 'Péremption (${list.length})'),
          actions: [
            Btn(
              label: tr('طباعة', 'Imprimer'),
              icon: Icons.print,
              width: 190,
              color: C.brand,
              border: C.brand,
              fg: Colors.white,
              onTap: list.isEmpty
                  ? null
                  : () async {
                      final ok = await pos.printDoc(expiryReceipt(pos.shop, list, n));
                      if (mounted) {
                        toast(
                          context,
                          ok
                              ? tr('أُرسلت إلى الطابعة', 'Envoyé à l’imprimante')
                              : pos.printError ?? tr('تعذّرت الطباعة', 'Impression impossible'),
                          error: !ok,
                        );
                      }
                    },
            ),
          ],
        ),
        const SizedBox(height: 12),
        _tabs(pos.lowStock(pos.number('lowLimit', 10)).length, list.length),
        const SizedBox(height: 12),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                    tr('لا توجد منتجات قريبة من انتهاء الصلاحية', 'Aucun produit proche de la péremption'),
                    style: ts(22, color: C.muted),
                  ),
                )
              : ListView.builder(
                  itemExtent: 84,
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final p = list[i];
                    final left = p.daysLeft(n)!;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: cardBox(color: left < 0 ? const Color(0xFFFBE0DC) : C.card, radius: 18),
                      child: Row(
                        children: [
                          Expanded(child: Text(p.name, maxLines: 1, style: ts(20))),
                          SizedBox(
                            width: 170,
                            child: Text(dateLabel(p.expiry!), style: ts(20, w: FontWeight.w800)),
                          ),
                          SizedBox(
                            width: 220,
                            child: Text(
                              left < 0
                                  ? tr('منتهية منذ ${-left} يوم', 'Périmé depuis ${-left} jours')
                                  : (left == 0
                                        ? tr('تنتهي اليوم', 'Expire aujourd’hui')
                                        : tr('تنتهي بعد $left يوم', 'Expire dans $left jours')),
                              style: ts(19, w: FontWeight.w800, color: left <= 0 ? C.red : C.accentInk),
                            ),
                          ),
                          if (p.stock != null)
                            SizedBox(
                              width: 140,
                              child: Text(
                                tr(
                                  'الكمية: ${qtyText(p.stock!, p.byWeight)}',
                                  'Quantité : ${qtyText(p.stock!, p.byWeight)}',
                                ),
                                style: ts(16, color: C.muted),
                              ),
                            ),
                          Btn(
                            label: tr('تاريخ جديد', 'Nouvelle date'),
                            icon: Icons.event,
                            width: 180,
                            height: 60,
                            onTap: () async {
                              final d = await askDate(
                                context,
                                tr('صلاحية ${p.name}', 'Péremption : ${p.name}'),
                                n,
                                initial: p.expiry,
                              );
                              if (d != null) pos.setExpiry(p, d == noDate ? null : d);
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Future<void> _print(List<Product> low) async {
    final ok = await pos.printDoc(lowStockReceipt(pos.shop, limit, low, pos.supplier, pos.now()));
    if (mounted) {
      toast(
        context,
        ok
            ? tr('أُرسلت إلى الطابعة', 'Envoyé à l’imprimante')
            : pos.printError ?? tr('تعذّرت الطباعة', 'Impression impossible'),
        error: !ok,
      );
    }
  }

  Future<void> _export(List<Product> low) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File(p.join(dir.path, 'low-stock-${dayKey(pos.now())}.csv'));
      await file.writeAsString(lowStockCsv(low, pos.supplier), flush: true);
      if (mounted) toast(context, tr('حُفظ الملف: ${file.path}', 'Fichier enregistré : ${file.path}'));
    } on Exception {
      if (mounted) toast(context, tr('تعذّر حفظ الملف', 'Impossible d’enregistrer le fichier'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: ListenableBuilder(
      listenable: pos,
      builder: (context, _) {
        final low = pos.lowStock(limit);
        if (dates) return Padding(padding: const EdgeInsets.all(14), child: _expiry());
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                tr('النواقص (${low.length})', 'Manquants (${low.length})'),
                actions: [
                  Btn(
                    label: tr('حفظ ملف', 'Enregistrer un fichier'),
                    icon: Icons.download,
                    width: 170,
                    onTap: low.isEmpty ? null : () => _export(low),
                  ),
                  Btn(
                    label: tr('طباعة', 'Imprimer'),
                    icon: Icons.print,
                    width: 190,
                    color: C.brand,
                    border: C.brand,
                    fg: Colors.white,
                    onTap: low.isEmpty ? null : () => _print(low),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _tabs(low.length, pos.expiring(pos.number('expiryDays', 7)).length),
              const SizedBox(height: 12),
              Expanded(
                child: low.isEmpty
                    ? Center(
                        child: Text(
                          tr('لا توجد منتجات ناقصة', 'Aucun produit manquant'),
                          style: ts(22, color: C.muted),
                        ),
                      )
                    : ListView.builder(
                        itemExtent: 84,
                        itemCount: low.length,
                        itemBuilder: (context, i) {
                          final item = low[i];
                          final s = pos.supplier(item.supplierId);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            decoration: cardBox(radius: 18),
                            child: Row(
                              children: [
                                const SizedBox(width: 8),
                                Expanded(child: Text(item.name, maxLines: 1, style: ts(20))),
                                SizedBox(
                                  width: 170,
                                  child: Text(
                                    tr(
                                      'بقي ${qtyText(item.stock! < 0 ? 0 : item.stock!, item.byWeight)}',
                                      'Reste ${qtyText(item.stock! < 0 ? 0 : item.stock!, item.byWeight)}',
                                    ),
                                    style: ts(21, w: FontWeight.w800, color: C.red),
                                  ),
                                ),
                                SizedBox(
                                  width: 260,
                                  child: Text(
                                    s?.name ?? tr('بدون مورّد', 'Sans fournisseur'),
                                    maxLines: 1,
                                    style: ts(18),
                                  ),
                                ),
                                SizedBox(
                                  width: 200,
                                  child: Text(
                                    s?.phone ?? '',
                                    textDirection: TextDirection.ltr,
                                    style: ts(22, w: FontWeight.w800),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

/// Opens correctly in Excel thanks to the byte order mark.
String lowStockCsv(List<Product> low, Supplier? Function(int?) supplier) => csvText([
  [tr('المنتج', 'Produit'), tr('الكمية', 'Quantité'), tr('المورّد', 'Fournisseur'), tr('الهاتف', 'Téléphone')],
  for (final x in low)
    [x.name, qtyText(x.stock!, x.byWeight), supplier(x.supplierId)?.name ?? '', supplier(x.supplierId)?.phone ?? ''],
]);
