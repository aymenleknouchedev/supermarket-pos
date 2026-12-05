import 'dart:io';

import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../state/pos.dart';
import '../update/updater.dart';
import 'widgets.dart';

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
                  alignment: Alignment.centerLeft,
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
  late String grams = widget.initial == null ? '' : '${(widget.initial! * 1000).round()}';

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    final kg = (int.tryParse(grams) ?? 0) / 1000;
    return Column(
      children: [
        ModalHeader(
          line.name,
          subtitle: '${money(line.price)} دج للكيلوغرام',
          leading: ArtBox(line.art, line.category),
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
                    _Lcd([('الوزن (كغ)', kilos(kg), true), ('الثمن (دج)', money(line.price * kg), false)]),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (final (i, q) in const [
                          (250, '¼', 'ربع كيلو'),
                          (500, '½', 'نصف'),
                          (1000, '1', 'كيلو'),
                          (2000, '2', 'كيلوين'),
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
                      label: 'تأكيد الوزن',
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
                    Text('اكتب الوزن بالغرام', style: ts(15, color: C.muted)),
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
}) => showModal<int>(context, width: 480, height: 720, child: _Number(title, label, action, unitPrice, leading));

class _Number extends StatefulWidget {
  const _Number(this.title, this.label, this.action, this.unitPrice, this.leading);
  final String title;
  final String label;
  final String action;
  final int? unitPrice;
  final Widget? leading;

  @override
  State<_Number> createState() => _NumberState();
}

class _NumberState extends State<_Number> {
  String text = '';

  @override
  Widget build(BuildContext context) {
    final n = int.tryParse(text) ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ModalHeader(widget.title, leading: widget.leading),
        const SizedBox(height: 14),
        _Lcd([
          (widget.label, money(n), true),
          if (widget.unitPrice != null) ('الثمن (دج)', money(widget.unitPrice! * n), false),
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
          onTap: n > 0 ? () => Navigator.pop(context, n) : null,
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
              child: TextBox(controller: query, hint: 'اكتب اسم المنتج', onChanged: () => setState(() {})),
            ),
            const SizedBox(width: 12),
            Btn(icon: Icons.close, width: 64, onTap: () => Navigator.pop(context)),
          ],
        ),
        const SizedBox(height: 12),
        Expanded(
          child: found.isEmpty
              ? Center(
                  child: Text('لا يوجد منتج بهذا الاسم', style: ts(20, color: C.muted)),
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
                            ArtBox(p.art, p.category, size: 70),
                            const SizedBox(width: 10),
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
  String fold(String s) => s.toLowerCase().replaceAll(RegExp('[أإآ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي');
  return fold(p.name).contains(fold(query)) || (p.barcode?.contains(query) ?? false);
}

class TextBox extends StatelessWidget {
  const TextBox({super.key, required this.controller, required this.hint, this.onChanged, this.onTap});
  final TextEditingController controller;
  final String hint;
  final VoidCallback? onChanged;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: (_) => onChanged?.call(),
    onTap: onTap,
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

String clockText(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

Future<void> showHeld(BuildContext context, Pos pos) => showModal<void>(
  context,
  width: 620,
  height: 620,
  child: ListenableBuilder(
    listenable: pos,
    builder: (context, _) => Column(
      children: [
        const ModalHeader('الفواتير المعلّقة', subtitle: 'اضغط على فاتورة لاسترجاعها'),
        const SizedBox(height: 14),
        Expanded(
          child: pos.held.isEmpty
              ? Center(
                  child: Text('لا توجد فواتير معلّقة', style: ts(20, color: C.muted)),
                )
              : ListView(
                  children: [
                    for (final h in pos.held)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Tap(
                          onTap: () {
                            pos.resume(h);
                            Navigator.pop(context);
                          },
                          child: Container(
                            height: 90,
                            padding: const EdgeInsets.symmetric(horizontal: 18),
                            decoration: cardBox(radius: 18),
                            child: Row(
                              children: [
                                Text(clockText(h.at), style: ts(22, w: FontWeight.w800)),
                                const SizedBox(width: 18),
                                Expanded(
                                  child: Text(
                                    h.lines.map((l) => l.name).join('، '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: ts(16, w: FontWeight.w500),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text('${money(h.total)} دج', style: ts(22, w: FontWeight.w800)),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    ),
  ),
);

/// Today's takings, recent sales and the way out of the full-screen app.
Future<void> showMore(BuildContext context, Pos pos, Updater? updater) => showModal<void>(
  context,
  width: 1000,
  height: 700,
  child: ListenableBuilder(
    listenable: pos,
    builder: (context, _) {
      final today = DateUtils.dateOnly(pos.now());
      final (count, total) = pos.db.salesSince(today);
      final sales = pos.db.recentSales();
      return Column(
        children: [
          const ModalHeader('المزيد'),
          const SizedBox(height: 14),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 340,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: C.dock, borderRadius: BorderRadius.circular(22)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('مبيعات اليوم', style: ts(17, color: C.dockInk)),
                            Text(
                              '${money(total)} دج',
                              style: ts(40, w: FontWeight.w800, color: Colors.white),
                            ),
                            Text('عدد الفواتير: $count', style: ts(16, color: C.dockInk)),
                          ],
                        ),
                      ),
                      const Spacer(),
                      if (updater != null) ...[_UpdateRow(updater), const SizedBox(height: 10)],
                      if (pos.products.any((p) => p.demo)) ...[
                        Btn(
                          label: 'حذف المنتجات التجريبية',
                          height: 68,
                          onTap: () async {
                            if (await confirm(
                              context,
                              'حذف المنتجات التجريبية؟',
                              'ستُحذف المنتجات التي جاءت كمثال. منتجاتك أنت تبقى.',
                              'حذف',
                            )) {
                              pos.deleteDemoProducts();
                            }
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                      Btn(
                        label: 'إغلاق البرنامج',
                        icon: Icons.logout,
                        height: 68,
                        onTap: () async {
                          if (await confirm(context, 'إغلاق البرنامج؟', 'ستعود إلى شاشة ويندوز.', 'إغلاق')) {
                            await windowManager.destroy();
                          }
                        },
                      ),
                      if (Platform.isWindows) ...[
                        const SizedBox(height: 10),
                        Btn(
                          label: 'إطفاء الحاسوب',
                          icon: Icons.power_settings_new,
                          fg: C.red,
                          height: 68,
                          onTap: () async {
                            if (await confirm(context, 'إطفاء الحاسوب؟', 'الفاتورة المفتوحة تبقى محفوظة.', 'إطفاء')) {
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
                          child: Text('لا توجد مبيعات بعد', style: ts(20, color: C.muted)),
                        )
                      : ListView(
                          children: [
                            for (final s in sales)
                              Container(
                                height: 74,
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                decoration: cardBox(radius: 16),
                                child: Row(
                                  children: [
                                    Text('فاتورة ${s.number}', style: ts(18)),
                                    const SizedBox(width: 14),
                                    Text(
                                      '${s.at.day}/${s.at.month}  ${clockText(s.at)}',
                                      style: ts(15, w: FontWeight.w500, color: C.muted),
                                    ),
                                    const Spacer(),
                                    Text(
                                      '${money(s.total)} دج',
                                      style: ts(
                                        21,
                                        w: FontWeight.w800,
                                        color: s.voided ? C.muted : C.ink,
                                      ).copyWith(decoration: s.voided ? TextDecoration.lineThrough : null),
                                    ),
                                    const SizedBox(width: 14),
                                    SizedBox(
                                      width: 100,
                                      child: s.voided
                                          ? Text(
                                              'ملغاة',
                                              textAlign: TextAlign.center,
                                              style: ts(16, color: C.red),
                                            )
                                          : Btn(
                                              label: 'إلغاء',
                                              fg: C.red,
                                              height: 52,
                                              onTap: () async {
                                                if (await confirm(
                                                  context,
                                                  'إلغاء الفاتورة ${s.number}؟',
                                                  'لن تُحسب في مبيعات اليوم.',
                                                  'إلغاء الفاتورة',
                                                )) {
                                                  pos.voidSale(s.id);
                                                }
                                              },
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ],
      );
    },
  ),
);

class _UpdateRow extends StatefulWidget {
  const _UpdateRow(this.updater);
  final Updater updater;

  @override
  State<_UpdateRow> createState() => _UpdateRowState();
}

class _UpdateRowState extends State<_UpdateRow> {
  String? message;
  bool checking = false;

  Future<void> _check() async {
    setState(() => checking = true);
    final result = await widget.updater.check();
    if (!mounted) return;
    setState(() {
      checking = false;
      message = switch (result) {
        CheckResult.upToDate => 'البرنامج محدّث',
        CheckResult.ready => 'التحديث جاهز، يظهر عند إغلاق هذه النافذة والفاتورة فارغة',
        CheckResult.offline => 'تعذّر الاتصال، تحقق من الإنترنت',
      };
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        message ?? 'الإصدار 1.0.${widget.updater.current}',
        textAlign: TextAlign.center,
        style: ts(14, color: C.muted),
      ),
      const SizedBox(height: 6),
      Btn(
        label: checking ? 'جاري البحث…' : 'البحث عن تحديث',
        icon: Icons.refresh,
        height: 64,
        onTap: checking ? null : _check,
      ),
    ],
  );
}
