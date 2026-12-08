import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../devices/receipt.dart';
import '../state/pos.dart';
import 'dialogs.dart';
import 'products.dart';
import 'widgets.dart';
import '../core/i18n.dart';

enum _Show { all, left, different }

/// The owner's stock count: compare what the program says with the shelf, to
/// find goods or money taken without being recorded.
class CountScreen extends StatefulWidget {
  const CountScreen(this.pos, {super.key});
  final Pos pos;

  @override
  State<CountScreen> createState() => _CountScreenState();
}

class _CountScreenState extends State<CountScreen> {
  final query = TextEditingController();
  _Show show = _Show.all;

  Pos get pos => widget.pos;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> _write(Product p) async {
    final actual = await showModal<double>(context, width: 480, height: 720, child: _Actual(p));
    if (actual != null) pos.check(p, actual);
  }

  Future<void> _scanned(String code) async {
    final p = pos.byBarcode(code);
    if (p == null) {
      pos.sounds.error();
      return toast(context, tr('باركود غير مسجّل: $code', 'Code-barres inconnu : $code'), error: true);
    }
    pos.sounds.scanned();
    await _write(p);
  }

  Future<void> _finish() async {
    final left = pos.products.length - pos.countDraft.length;
    final sure = await confirm(
      context,
      tr('إنهاء الجرد؟', 'Terminer l’inventaire ?'),
      tr(
        'تُصحَّح كميات المنتجات المفحوصة. ${left > 0 ? 'بقي $left منتجاً دون فحص ولن تتغير.' : ''}',
        'Les quantités des produits vérifiés seront corrigées. ${left > 0 ? '$left produits non vérifiés ne changeront pas.' : ''}',
      ),
      tr('إنهاء الجرد', 'Terminer l’inventaire'),
    );
    if (!sure || !mounted) return;
    await showCount(context, pos, pos.finishCount());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: BarcodeListener(
      onCode: _scanned,
      child: ListenableBuilder(
        listenable: pos,
        builder: (context, _) {
          final draft = pos.countDraft;
          final sofar = StockCount(pos.now(), draft.values.toList());
          final q = query.text.trim();
          final list = [
            for (final p in pos.products)
              if (matchesQuery(p, q) &&
                  switch (show) {
                    _Show.all => true,
                    _Show.left => !draft.containsKey(p.id),
                    _Show.different => (draft[p.id]?.missing ?? false) || (draft[p.id]?.extra ?? false),
                  })
                p,
          ]..sort((a, b) => a.name.compareTo(b.name));
          return Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageHeader(
                  tr('الجرد', 'Inventaire'),
                  actions: [
                    Btn(
                      label: q.isEmpty ? tr('بحث', 'Rechercher') : q,
                      icon: Icons.search,
                      width: 160,
                      onTap: () => typeQuery(context, query, () => setState(() {})),
                    ),
                    if (q.isNotEmpty) Btn(icon: Icons.close, width: 60, onTap: () => setState(query.clear)),
                    Btn(
                      label: tr('السجل', 'Historique'),
                      icon: Icons.history,
                      width: 140,
                      onTap: () => _history(context),
                    ),
                    Btn(
                      label: tr('من جديد', 'Recommencer'),
                      icon: Icons.restart_alt,
                      width: 160,
                      onTap: draft.isEmpty
                          ? null
                          : () async {
                              if (await confirm(
                                context,
                                tr('مسح الجرد الحالي؟', 'Effacer l’inventaire en cours ?'),
                                tr('تُمسح علامات الفحص فقط.', 'Seules les coches de vérification sont effacées.'),
                                tr('مسح', 'Effacer'),
                              )) {
                                pos.discardCount();
                              }
                            },
                    ),
                    Btn(
                      label: tr('إنهاء الجرد', 'Terminer l’inventaire'),
                      icon: Icons.done_all,
                      width: 200,
                      color: C.brand,
                      border: C.brand,
                      fg: Colors.white,
                      onTap: draft.isEmpty ? null : _finish,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Choice(tr('الكل', 'Tout'), show == _Show.all, () => setState(() => show = _Show.all), width: 100),
                    const SizedBox(width: 8),
                    Choice(
                      tr('لم يُفحص', 'Non vérifiés'),
                      show == _Show.left,
                      () => setState(() => show = _Show.left),
                      width: 140,
                    ),
                    const SizedBox(width: 8),
                    Choice(
                      tr('الفروقات', 'Écarts'),
                      show == _Show.different,
                      () => setState(() => show = _Show.different),
                      width: 140,
                    ),
                    const Spacer(),
                    Text(
                      tr(
                        'فُحص ${draft.length} من ${pos.products.length}',
                        'Vérifiés : ${draft.length} sur ${pos.products.length}',
                      ),
                      style: ts(18),
                    ),
                    const SizedBox(width: 24),
                    Text(
                      tr(
                        'نقص: ${sofar.missing.length} · ${money(sofar.lostValue)} دج',
                        'Manque : ${sofar.missing.length} · ${money(sofar.lostValue)} DA',
                      ),
                      style: ts(20, w: FontWeight.w800, color: sofar.missing.isEmpty ? C.muted : C.red),
                    ),
                  ],
                ),
                if (pos.hasOpenBills)
                  Text(
                    tr(
                      'تنبيه: توجد فواتير مفتوحة، منتجاتها ما زالت محسوبة في الكمية المسجّلة.',
                      'Attention : des tickets sont ouverts, leurs produits comptent encore dans la quantité enregistrée.',
                    ),
                    style: ts(14, color: C.red),
                  ),
                const SizedBox(height: 10),
                Expanded(
                  child: ListView.builder(
                    itemExtent: 84,
                    itemCount: list.length,
                    itemBuilder: (context, i) => _row(list[i], draft[list[i].id]),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _row(Product p, CountItem? item) {
    final String status;
    final Color color;
    if (item == null) {
      (status, color) = ('', C.card);
    } else if (item.missing) {
      (status, color) = (
        tr(
          'ينقص ${qtyText(-item.difference, p.byWeight)} · ${money(-item.value)} دج',
          'Manque ${qtyText(-item.difference, p.byWeight)} · ${money(-item.value)} DA',
        ),
        const Color(0xFFFBE0DC),
      );
    } else if (item.extra) {
      (status, color) = (
        tr('زيادة ${qtyText(item.difference, p.byWeight)}', 'Surplus ${qtyText(item.difference, p.byWeight)}'),
        C.selected,
      );
    } else {
      (status, color) = (
        item.expected == null
            ? tr('سُجّل ${qtyText(item.actual, p.byWeight)}', 'Compté ${qtyText(item.actual, p.byWeight)}')
            : tr('صحيح', 'Correct'),
        const Color(0xFFE0F2E6),
      );
    }
    final shown = item?.expected ?? p.stock;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: cardBox(color: color, radius: 18),
      child: Row(
        children: [
          const SizedBox(width: 8),
          Expanded(
            child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(18)),
          ),
          SizedBox(
            width: 200,
            child: Text(
              shown == null
                  ? tr('المسجّل: —', 'Enregistré : —')
                  : tr('المسجّل: ${qtyText(shown, p.byWeight)}', 'Enregistré : ${qtyText(shown, p.byWeight)}'),
              style: ts(20, w: FontWeight.w800),
            ),
          ),
          SizedBox(width: 260, child: Text(status, maxLines: 2, style: ts(16))),
          Btn(
            label: tr('صحيح', 'Correct'),
            icon: Icons.check,
            width: 130,
            height: 60,
            color: C.brand,
            border: C.brand,
            fg: Colors.white,
            onTap: p.stock == null ? null : () => pos.check(p),
          ),
          const SizedBox(width: 8),
          Btn(
            label: p.stock == null ? tr('اكتب العدد', 'Écrire le nombre') : tr('خطأ', 'Faux'),
            icon: Icons.edit,
            width: 180,
            height: 60,
            onTap: () => _write(p),
          ),
          const SizedBox(width: 8),
          Btn(icon: Icons.undo, width: 60, height: 60, onTap: item == null ? null : () => pos.uncheck(p.id!)),
        ],
      ),
    );
  }

  Future<void> _history(BuildContext context) {
    final past = pos.db.counts();
    return showModal<void>(
      context,
      width: 720,
      height: 640,
      child: Builder(
        builder: (context) => Column(
          children: [
            ModalHeader(tr('عمليات الجرد السابقة', 'Inventaires précédents')),
            const SizedBox(height: 12),
            Expanded(
              child: past.isEmpty
                  ? Center(
                      child: Text(
                        tr('لا توجد عمليات جرد بعد', 'Aucun inventaire pour le moment'),
                        style: ts(19, color: C.muted),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final c in past)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Btn(
                              label: tr(
                                '${stampText(c.at)}   فُحص ${c.items.length}   نقص ${money(c.lostValue)} دج',
                                '${stampText(c.at)}   vérifiés ${c.items.length}   manque ${money(c.lostValue)} DA',
                              ),
                              height: 72,
                              onTap: () => showCount(context, pos, c),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The result of one count.
Future<void> showCount(BuildContext context, Pos pos, StockCount count) => showModal<void>(
  context,
  width: 900,
  height: 700,
  child: Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ModalHeader(
          tr('نتيجة الجرد', 'Résultat de l’inventaire'),
          subtitle: tr(
            '${stampText(count.at)} · فُحص ${count.items.length} منتجاً',
            '${stampText(count.at)} · ${count.items.length} produits vérifiés',
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: count.missing.isEmpty ? C.brand : C.red,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            count.missing.isEmpty
                ? tr('لا يوجد نقص', 'Aucun manque')
                : tr(
                    'نقص في ${count.missing.length} منتجات: ${money(count.lostValue)} دج بسعر البيع '
                        '(${money(count.lostCost)} دج بسعر الشراء)',
                    'Manque sur ${count.missing.length} produits : ${money(count.lostValue)} DA au prix de vente '
                        '(${money(count.lostCost)} DA au prix d’achat)',
                  ),
            textAlign: TextAlign.center,
            style: ts(21, w: FontWeight.w800, color: Colors.white),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView(
            children: [
              for (final i in [...count.missing, ...count.extra])
                Container(
                  height: 66,
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: cardBox(radius: 16),
                  child: Row(
                    children: [
                      Expanded(child: Text(i.name, maxLines: 1, style: ts(18))),
                      Text(
                        tr(
                          'المسجّل ${qtyText(i.expected!, i.byWeight)} · الموجود ${qtyText(i.actual, i.byWeight)}',
                          'Enregistré ${qtyText(i.expected!, i.byWeight)} · Trouvé ${qtyText(i.actual, i.byWeight)}',
                        ),
                        style: ts(15, color: C.muted),
                      ),
                      const SizedBox(width: 20),
                      Text(
                        i.missing ? tr('${money(-i.value)} دج', '${money(-i.value)} DA') : tr('زيادة', 'Surplus'),
                        style: ts(19, w: FontWeight.w800, color: i.missing ? C.red : C.ink),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Btn(
          label: tr('طباعة النتيجة', 'Imprimer le résultat'),
          icon: Icons.print,
          height: 72,
          onTap: () async {
            final ok = await pos.printDoc(countReceipt(pos.shop, count));
            if (!ok && context.mounted) {
              toast(context, pos.printError ?? tr('تعذّرت الطباعة', 'Impression impossible'), error: true);
            }
          },
        ),
      ],
    ),
  ),
);

class _Actual extends StatefulWidget {
  const _Actual(this.product);
  final Product product;

  @override
  State<_Actual> createState() => _ActualState();
}

class _ActualState extends State<_Actual> {
  String text = '';

  @override
  Widget build(BuildContext context) => BarcodeListener(
    onEnter: () {
      final v = double.tryParse(text);
      if (v != null) Navigator.pop(context, v);
    },
    child: _view(context),
  );

  Widget _view(BuildContext context) {
    final p = widget.product;
    final value = double.tryParse(text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ModalHeader(
          p.name,
          subtitle: p.stock == null
              ? tr('الكمية غير مسجّلة', 'Quantité non enregistrée')
              : tr('المسجّل: ${qtyText(p.stock!, p.byWeight)}', 'Enregistré : ${qtyText(p.stock!, p.byWeight)}'),
          leading: ArtBox(p.icon),
        ),
        const SizedBox(height: 12),
        ValueBox(tr('العدد الموجود فعلاً', 'Nombre réellement présent'), text, on: true, onTap: () {}),
        const SizedBox(height: 12),
        Expanded(
          child: NumPad(
            doubleZero: false,
            decimal: p.byWeight,
            onKey: (k) => setState(() {
              if (k == 'C') {
                text = '';
              } else if (k == '⌫') {
                if (text.isNotEmpty) text = text.substring(0, text.length - 1);
              } else if (k == '.') {
                if (!text.contains('.')) text = '${text.isEmpty ? '0' : text}.';
              } else if (text.length < 7) {
                text += k;
              }
            }),
          ),
        ),
        if (p.byWeight) ...[
          const SizedBox(height: 10),
          Btn(
            label: tr('فاصلة عشرية  .', 'Virgule décimale  .'),
            height: 54,
            onTap: () {
              if (!text.contains('.')) setState(() => text = '${text.isEmpty ? '0' : text}.');
            },
          ),
        ],
        const SizedBox(height: 10),
        Btn(
          label: tr('تأكيد', 'Valider'),
          height: 76,
          size: 24,
          color: C.brand,
          border: C.brand,
          fg: Colors.white,
          onTap: value == null ? null : () => Navigator.pop(context, value),
        ),
      ],
    );
  }
}
