import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../state/pos.dart';
import 'dates.dart';
import 'products.dart';
import 'widgets.dart';
import '../core/i18n.dart';

/// Everything that happened, to the second, to look up on the cameras.
class AuditScreen extends StatefulWidget {
  const AuditScreen(this.pos, {super.key});
  final Pos pos;

  @override
  State<AuditScreen> createState() => _AuditScreenState();
}

class _AuditScreenState extends State<AuditScreen> {
  int back = 0;

  /// null: what matters (not ordinary sales); 'all': everything; else one kind.
  String? only;

  Pos get pos => widget.pos;

  static const _colors = {
    'bill': Color(0xFFFBE0DC),
    'sale': Color(0xFFE6EEF9),
    'cash': Color(0xFFFFF1C9),
    'credit': Color(0xFFF3E2F7),
    'stock': Color(0xFFE0F2E6),
    'owner': Color(0xFFE9E4D6),
    'app': Color(0xFFE9E4D6),
  };

  @override
  Widget build(BuildContext context) {
    final n = pos.now();
    final day = DateTime(n.year, n.month, n.day - back);
    final all = pos.db.audit(day);
    final list = [
      for (final e in all)
        if (only == 'all' ||
            (only == null
                ? e.kind != 'sale' ||
                      e.text.startsWith(tr('تراجع', 'Annuler la vente')) ||
                      e.text.startsWith(tr('إلغاء', 'Annuler'))
                : e.kind == only))
          e,
    ];
    return Scaffold(
      backgroundColor: C.bg,
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              tr('سجل المراقبة', 'Journal de contrôle'),
              actions: [
                Btn(icon: Icons.arrow_forward, width: 64, onTap: () => setState(() => back++)),
                SizedBox(
                  width: 210,
                  child: Text(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    back == 0
                        ? tr('اليوم ${dateLabel(day)}', 'Aujourd’hui ${dateLabel(day)}')
                        : (back == 1 ? tr('أمس ${dateLabel(day)}', 'Hier ${dateLabel(day)}') : dateLabel(day)),
                    textAlign: TextAlign.center,
                    style: ts(19, w: FontWeight.w800),
                  ),
                ),
                Btn(icon: Icons.arrow_back, width: 64, onTap: back == 0 ? null : () => setState(() => back--)),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 58,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Choice(tr('المهم', 'Important'), only == null, () => setState(() => only = null), width: 110),
                  const SizedBox(width: 6),
                  Choice(tr('كل شيء', 'Tout'), only == 'all', () => setState(() => only = 'all'), width: 120),
                  for (final k in auditKinds.keys) ...[
                    const SizedBox(width: 6),
                    Choice(auditKinds[k]!, only == k, () => setState(() => only = k), width: k == 'bill' ? 180 : 130),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              tr(
                'الوقت حسب ساعة الحاسوب: تأكد أنها مضبوطة مثل ساعة الكاميرات.',
                'Heure de l’ordinateur : vérifiez qu’elle est réglée comme celle des caméras.',
              ),
              style: ts(14, color: C.muted),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Text(tr('لا شيء في هذا اليوم', 'Rien ce jour-là'), style: ts(20, color: C.muted)),
                    )
                  : ListView.builder(
                      itemExtent: 76,
                      itemCount: list.length,
                      itemBuilder: (context, i) {
                        final e = list[i];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: cardBox(color: _colors[e.kind] ?? C.card, radius: 14),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 120,
                                child: Text(
                                  clockText(e.at, seconds: true),
                                  textDirection: TextDirection.ltr,
                                  textAlign: isRtl ? TextAlign.right : TextAlign.left,
                                  style: ts(21, w: FontWeight.w800),
                                ),
                              ),
                              SizedBox(
                                width: 130,
                                child: Text(auditKinds[e.kind] ?? e.kind, style: ts(15, color: C.muted)),
                              ),
                              Expanded(
                                child: Text(
                                  e.text,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: ts(16, height: 1.35),
                                ),
                              ),
                              if (e.amount != null)
                                SizedBox(
                                  width: 150,
                                  child: Text(
                                    tr('${money(e.amount!)} دج', '${money(e.amount!)} DA'),
                                    textAlign: TextAlign.end,
                                    style: ts(19, w: FontWeight.w800),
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
      ),
    );
  }
}
