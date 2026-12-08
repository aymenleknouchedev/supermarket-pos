import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../state/pos.dart';
import '../update/updater.dart';
import 'pin.dart';
import 'widgets.dart';
import '../core/i18n.dart';

class _Lcd extends StatelessWidget {
  const _Lcd(this.rows);
  final List<(String, String, bool)> rows;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
    decoration: BoxDecoration(
      color: const Color(0xFF0F1B14),
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: const Color(0xFF2A352E), width: 6),
    ),
    child: Column(
      children: [
        for (final (label, value, main) in rows)
          Row(
            children: [
              Text(label, style: ts(15, color: const Color(0xFF8DFFB4))),
              const SizedBox(width: 12),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerEnd,
                  child: Text(
                    value,
                    textDirection: TextDirection.ltr,
                    style: ts(
                      main ? 56 : 38,
                      w: FontWeight.w800,
                      color: main ? const Color(0xFF8DFFB4) : C.tag,
                      height: 1.25,
                    ),
                  ),
                ),
              ),
            ],
          ),
      ],
    ),
  );
}

/// Asks for a weight in grams and returns it in kilograms.
Future<double?> askWeight(BuildContext context, CartLine line, {double? initial}) =>
    showModal<double>(context, width: 860, height: 640, child: _Weigh(line, initial));

class _Weigh extends StatefulWidget {
  const _Weigh(this.line, this.initial);
  final CartLine line;
  final double? initial;

  @override
  State<_Weigh> createState() => _WeighState();
}

class _WeighState extends State<_Weigh> {
  void _confirm() {
    final kg = (int.tryParse(grams) ?? 0) / 1000;
    if (kg > 0) Navigator.pop(context, kg);
  }

  late String grams = widget.initial == null ? '' : '${(widget.initial! * 1000).round()}';

  @override
  Widget build(BuildContext context) => BarcodeListener(onEnter: _confirm, child: _view(context));

  Widget _view(BuildContext context) {
    final line = widget.line;
    final kg = (int.tryParse(grams) ?? 0) / 1000;
    return Column(
      children: [
        ModalHeader(
          line.name,
          subtitle: tr('${money(line.price)} دج للكيلوغرام', '${money(line.price)} DA le kilo'),
          leading: ArtBox(line.art),
        ),
        const SizedBox(height: 16),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Lcd([
                      (tr('الوزن (كغ)', 'Poids (kg)'), kilos(kg), true),
                      (tr('الثمن (دج)', 'Prix (DA)'), money(line.price * kg), false),
                    ]),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (final (i, q) in [
                          (250, '¼', tr('ربع كيلو', 'Quart')),
                          (500, '½', tr('نصف', 'Demi')),
                          (1000, '1', tr('كيلو', '1 kilo')),
                          (2000, '2', tr('كيلوين', '2 kilos')),
                        ].indexed) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: Tap(
                              onTap: () => setState(() => grams = '${q.$1}'),
                              child: Container(
                                height: 92,
                                decoration: cardBox(radius: 18),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(q.$2, style: ts(26, w: FontWeight.w800, height: 1.2)),
                                    Text(q.$3, style: ts(16)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const Spacer(),
                    Btn(
                      label: tr('تأكيد الوزن', 'Valider le poids'),
                      height: 82,
                      size: 24,
                      color: C.brand,
                      border: C.brand,
                      fg: Colors.white,
                      onTap: kg > 0 ? () => Navigator.pop(context, kg) : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(
                width: 340,
                child: Column(
                  children: [
                    Expanded(child: NumPad(onKey: (k) => setState(() => grams = typeDigit(grams, k, max: 5)))),
                    const SizedBox(height: 8),
                    Text(tr('اكتب الوزن بالغرام', 'Écrivez le poids en grammes'), style: ts(15, color: C.muted)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A single number: a quantity or a free price.
Future<int?> askNumber(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  int? unitPrice,
  Widget? leading,
  bool allowZero = false,
}) => showModal<int>(
  context,
  width: 480,
  height: 720,
  child: _Number(title, label, action, unitPrice, leading, allowZero),
);

class _Number extends StatefulWidget {
  const _Number(this.title, this.label, this.action, this.unitPrice, this.leading, this.allowZero);
  final bool allowZero;
  final String title;
  final String label;
  final String action;
  final int? unitPrice;
  final Widget? leading;

  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> {
  void _confirm() {
    final n = int.tryParse(text) ?? 0;
    if (n > 0 || widget.allowZero) Navigator.pop(context, n);
  }

  String text = '';

  @override
  Widget build(BuildContext context) => BarcodeListener(onEnter: _confirm, child: _view(context));

  Widget _view(BuildContext context) {
    final n = int.tryParse(text) ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ModalHeader(widget.title, leading: widget.leading),
        const SizedBox(height: 14),
        _Lcd([
          (widget.label, money(n), true),
          if (widget.unitPrice != null) (tr('الثمن (دج)', 'Prix (DA)'), money(widget.unitPrice! * n), false),
        ]),
        const SizedBox(height: 14),
        Expanded(child: NumPad(onKey: (k) => setState(() => text = typeDigit(text, k, max: 6)))),
        const SizedBox(height: 14),
        Btn(
          label: widget.action,
          height: 80,
          size: 24,
          color: C.brand,
          border: C.brand,
          fg: Colors.white,
          onTap: n > 0 || widget.allowZero ? () => Navigator.pop(context, n) : null,
        ),
      ],
    );
  }
}

Future<Product?> searchProduct(BuildContext context, Pos pos) =>
    showModal<Product>(context, width: 1180, height: 740, child: _Search(pos));

class _Search extends StatefulWidget {
  const _Search(this.pos);
  final Pos pos;

  @override
  State<_Search> createState() => _SearchState();
}

class _SearchState extends State<_Search> {
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = query.text.trim();
    final found = [
      for (final p in widget.pos.products)
        if (matchesQuery(p, q)) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: TextBox(
                controller: query,
                hint: tr('اكتب اسم المنتج', 'Écrivez le nom du produit'),
                autofocus: true,
                onChanged: () => setState(() {}),
                onSubmitted: () {
                  final q = query.text.trim();
                  final found = widget.pos.products.where((p) => matchesQuery(p, q));
                  if (found.isNotEmpty) Navigator.pop(context, found.first);
                },
              ),
            ),
            const SizedBox(width: 12),
            Btn(icon: Icons.close, width: 64, onTap: () => Navigator.pop(context)),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: found.isEmpty
              ? Center(
                  child: Text(
                    tr('لا يوجد منتج بهذا الاسم', 'Aucun produit avec ce nom'),
                    style: ts(20, color: C.muted),
                  ),
                )
              : GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisExtent: 88,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                  ),
                  itemCount: found.length,
                  itemBuilder: (context, i) {
                    final p = found[i];
                    return Tap(
                      onTap: () => Navigator.pop(context, p),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: cardBox(radius: 18),
                        child: Row(
                          children: [
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: ts(17)),
                            ),
                            Text(money(p.price), style: ts(22, w: FontWeight.w800)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 320,
          child: ArabicKeyboard(controller: query, onChanged: () => setState(() {})),
        ),
      ],
    );
  }
}

/// Matches by name or barcode, ignoring the usual Arabic spelling variants.
bool matchesQuery(Product p, String query) {
  if (query.isEmpty) return true;
  String fold(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâ]'), 'a')
      .replaceAll('ç', 'c');
  return fold(p.name).contains(fold(query)) || (p.barcode?.contains(query) ?? false);
}

class TextBox extends StatelessWidget {
  const TextBox({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.onTap,
    this.onSubmitted,
    this.autofocus = false,
  });
  final VoidCallback? onSubmitted;
  final bool autofocus;
  final TextEditingController controller;
  final String hint;
  final VoidCallback? onChanged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: (_) => onChanged?.call(),
    onTap: onTap,
    autofocus: autofocus,
    onSubmitted: onSubmitted == null ? null : (_) => onSubmitted!(),
    style: ts(22),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: ts(20, w: FontWeight.w500, color: C.muted),
      filled: true,
      fillColor: C.card,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: C.line, width: 1.5),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: C.brand, width: 2.5),
      ),
    ),
  );
}

/// Past receipts, updates and the way out of the full-screen app.
Future<void> showMore(BuildContext context, Pos pos, Updater? updater) => showModal<void>(
  context,
  width: 1040,
  height: 700,
  child: ListenableBuilder(
    listenable: pos,
    builder: (context, _) {
      final sales = pos.db.recentSales();
      return Column(
        children: [
          ModalHeader(tr('المزيد', 'Plus'), subtitle: tr('آخر الفواتير', 'Derniers tickets')),
          const SizedBox(height: 14),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 280,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 6),
                      Image.asset('assets/brand/izi_icon.png', width: 120, height: 120),
                      const SizedBox(height: 6),
                      Text(
                        'IZI Market',
                        textAlign: TextAlign.center,
                        style: ts(22, w: FontWeight.w800),
                      ),
                      if (buildNumber > 0)
                        Text(
                          '1.0.$buildNumber',
                          textAlign: TextAlign.center,
                          style: ts(15, color: C.muted),
                        ),
                      const Spacer(),
                      if (updater != null) ...[UpdateRow(updater), const SizedBox(height: 10)],
                      Btn(
                        label: tr('إغلاق البرنامج', 'Fermer le programme'),
                        icon: Icons.logout,
                        height: 68,
                        onTap: () async {
                          if (await confirm(
                            context,
                            tr('إغلاق البرنامج؟', 'Fermer le programme ?'),
                            tr('ستعود إلى شاشة ويندوز.', 'Vous reviendrez à l’écran de Windows.'),
                            tr('إغلاق', 'Fermer'),
                          )) {
                            pos.log('app', tr('إغلاق البرنامج', 'Fermer le programme'));
                            pos.backup(force: true);
                            await windowManager.destroy();
                          }
                        },
                      ),
                      if (Platform.isWindows) ...[
                        const SizedBox(height: 10),
                        Btn(
                          label: tr('إطفاء الحاسوب', 'Éteindre l’ordinateur'),
                          icon: Icons.power_settings_new,
                          fg: C.red,
                          height: 68,
                          onTap: () async {
                            if (await confirm(
                              context,
                              tr('إطفاء الحاسوب؟', 'Éteindre l’ordinateur ?'),
                              tr('الفواتير المفتوحة تبقى محفوظة.', 'Les tickets ouverts restent enregistrés.'),
                              tr('إطفاء', 'Éteindre'),
                            )) {
                              pos.log('app', tr('إطفاء الحاسوب', 'Éteindre l’ordinateur'));
                              pos.backup(force: true);
                              await Process.run('shutdown', ['/s', '/t', '0']);
                            }
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: sales.isEmpty
                      ? Center(
                          child: Text(
                            tr('لا توجد مبيعات بعد', 'Aucune vente pour le moment'),
                            style: ts(20, color: C.muted),
                          ),
                        )
                      : ListView(children: [for (final s in sales) _SaleRow(pos, s)]),
                ),
              ],
            ),
          ),
        ],
      );
    },
  ),
);

class _SaleRow extends StatelessWidget {
  const _SaleRow(this.pos, this.sale);
  final Pos pos;
  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final lines = pos.db.saleLines(sale.id);
    return Container(
      height: 78,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: cardBox(radius: 16),
      child: Row(
        children: [
          SizedBox(
            width: 130,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sale.customerId == null
                      ? tr('فاتورة ${sale.number}', 'Ticket ${sale.number}')
                      : tr(
                          'دين ${pos.customer(sale.customerId)?.name ?? ''}',
                          'Crédit ${pos.customer(sale.customerId)?.name ?? ''}',
                        ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(16, color: sale.customerId == null ? C.ink : C.red),
                ),
                Text(
                  '${sale.at.day}/${sale.at.month}  ${clockText(sale.at)}',
                  style: ts(13, w: FontWeight.w500, color: C.muted),
                ),
              ],
            ),
          ),
          Expanded(
            child: Text(
              lines.map((l) => l.name).join(tr('، ', ', ')),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: ts(14, w: FontWeight.w500, color: C.muted),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            tr('${money(sale.total)} دج', '${money(sale.total)} DA'),
            style: ts(
              19,
              w: FontWeight.w800,
              color: sale.voided ? C.muted : C.ink,
            ).copyWith(decoration: sale.voided ? TextDecoration.lineThrough : null),
          ),
          const SizedBox(width: 12),
          Btn(
            icon: Icons.print_outlined,
            width: 64,
            height: 56,
            onTap: () async {
              final ok = await pos.printDoc(pos.receiptFor(sale, lines));
              if (!ok && context.mounted) {
                toast(context, pos.printError ?? tr('تعذّرت الطباعة', 'Impression impossible'), error: true);
              }
            },
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 90,
            child: sale.voided
                ? Text(
                    tr('ملغاة', 'Annulé'),
                    textAlign: TextAlign.center,
                    style: ts(16, color: C.red),
                  )
                : Btn(
                    label: tr('إلغاء', 'Annuler'),
                    fg: C.red,
                    height: 56,
                    onTap: () async {
                      if (await requireOwner(
                        context,
                        pos,
                        tr('إلغاء الفاتورة ${sale.number}', 'Annuler le ticket ${sale.number}'),
                      )) {
                        pos.voidSale(sale);
                      }
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class UpdateRow extends StatefulWidget {
  const UpdateRow(this.updater, {super.key});
  final Updater updater;

  @override
  State<UpdateRow> createState() => _UpdateRowState();
}

class _UpdateRowState extends State<UpdateRow> {
  String? message;
  bool checking = false;

  Future<void> _check() async {
    setState(() => checking = true);
    final result = await widget.updater.check();
    if (!mounted) return;
    setState(() {
      checking = false;
      message = switch (result) {
        CheckResult.upToDate => tr('البرنامج محدّث', 'Le programme est à jour'),
        CheckResult.ready => tr(
          'التحديث جاهز، يظهر عند إغلاق هذه النافذة والفاتورة فارغة',
          'Mise à jour prête : elle s’affiche à la fermeture de cette fenêtre, ticket vide',
        ),
        CheckResult.offline => tr('تعذّر الاتصال، تحقق من الإنترنت', 'Connexion impossible, vérifiez Internet'),
      };
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        message ?? tr('الإصدار 1.0.${widget.updater.current}', 'Version 1.0.${widget.updater.current}'),
        textAlign: TextAlign.center,
        style: ts(14, color: C.muted),
      ),
      const SizedBox(height: 6),
      Btn(
        label: checking ? tr('جاري البحث…', 'Recherche…') : tr('البحث عن تحديث', 'Rechercher une mise à jour'),
        icon: Icons.refresh,
        height: 64,
        onTap: checking ? null : _check,
      ),
    ],
  );
}

/// A line of text typed on the on-screen keyboard.
Future<String?> askText(BuildContext context, String title, String initial) =>
    showModal<String>(context, width: 1100, height: 640, child: _Text(title, initial));

class _Text extends StatefulWidget {
  const _Text(this.title, this.initial);
  final String title;
  final String initial;

  @override
  State<_Text> createState() => _TextState();
}

class _TextState extends State<_Text> {
  late final value = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ModalHeader(widget.title),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: TextBox(
              controller: value,
              hint: widget.title,
              autofocus: true,
              onSubmitted: () => Navigator.pop(context, value.text.trim()),
            ),
          ),
          const SizedBox(width: 10),
          Btn(
            label: tr('حفظ', 'Enregistrer'),
            width: 160,
            height: 64,
            color: C.brand,
            border: C.brand,
            fg: Colors.white,
            onTap: () => Navigator.pop(context, value.text.trim()),
          ),
        ],
      ),
      const SizedBox(height: 12),
      Expanded(child: ArabicKeyboard(controller: value)),
    ],
  );
}
