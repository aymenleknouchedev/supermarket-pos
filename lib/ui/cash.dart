import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../state/pos.dart';
import 'dialogs.dart';
import 'forms.dart';
import 'pin.dart';
import 'widgets.dart';
import '../core/i18n.dart';

/// Money taken out of the drawer. Anyone records it; only the owner deletes.
/// Shows no day totals: those are the owner's, in the analytics.
class CashScreen extends StatelessWidget {
  const CashScreen(this.pos, {super.key});
  final Pos pos;

  Future<void> _add(BuildContext context, String kind) async {
    final amount = await askNumber(
      context,
      title: moveKinds[kind]!,
      label: tr('المبلغ (دج)', 'Montant (DA)'),
      action: tr('التالي', 'Suivant'),
    );
    if (amount == null || !context.mounted) return;
    String? note;
    if (kind == 'supplier') {
      final id = await pickSupplier(context, pos, null);
      if (id == null || !context.mounted) return;
      note = id == 0 ? await askText(context, tr('اسم المورّد', 'Nom du fournisseur'), '') : pos.supplier(id)!.name;
    } else {
      note = await askText(
        context,
        kind == 'expense'
            ? tr('سبب المصروف', 'Motif de la dépense')
            : tr('من أخذ المال ولماذا؟', 'Qui a pris l’argent et pourquoi ?'),
        '',
      );
    }
    if (note == null || !context.mounted) return;
    pos.addMove(kind, amount, note.trim());
    toast(
      context,
      tr('سُجّل: ${moveKinds[kind]} ${money(amount)} دج', 'Enregistré : ${moveKinds[kind]} ${money(amount)} DA'),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: ListenableBuilder(
      listenable: pos,
      builder: (context, _) {
        final moves = pos.db.moves(pos.now());
        final out = moves.where((m) => !m.comesIn).fold(0, (s, m) => s + m.amount);
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(tr('الصندوق', 'Caisse')),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (final (kind, icon) in [
                    ('expense', Icons.receipt_long),
                    ('supplier', Icons.local_shipping_outlined),
                    ('withdraw', Icons.outbox_outlined),
                  ]) ...[
                    if (kind != 'expense') const SizedBox(width: 12),
                    Expanded(
                      child: Btn(
                        key: ValueKey('move $kind'),
                        label: moveKinds[kind],
                        icon: icon,
                        height: 110,
                        size: 24,
                        onTap: () => _add(context, kind),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(tr('حركات اليوم', 'Mouvements du jour'), style: ts(20, w: FontWeight.w800)),
                  const Spacer(),
                  Text(
                    tr('خرج من الصندوق اليوم: ${money(out)} دج', 'Sorti de la caisse aujourd’hui : ${money(out)} DA'),
                    style: ts(18, color: C.red),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: moves.isEmpty
                    ? Center(
                        child: Text(
                          tr('لم يُسجّل شيء اليوم', 'Rien n’a été enregistré aujourd’hui'),
                          style: ts(20, color: C.muted),
                        ),
                      )
                    : ListView(
                        children: [
                          for (final m in moves)
                            Container(
                              height: 70,
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 14),
                              decoration: cardBox(radius: 16),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 110,
                                    child: Text(
                                      clockText(m.at, seconds: true),
                                      textDirection: TextDirection.ltr,
                                      textAlign: isRtl ? TextAlign.right : TextAlign.left,
                                      style: ts(18, w: FontWeight.w800),
                                    ),
                                  ),
                                  SizedBox(width: 170, child: Text(moveKinds[m.kind]!, style: ts(17))),
                                  Expanded(
                                    child: Text(m.note, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(17)),
                                  ),
                                  Text(
                                    tr(
                                      '${m.comesIn ? '+' : '−'}${money(m.amount)} دج',
                                      '${m.comesIn ? '+' : '−'}${money(m.amount)} DA',
                                    ),
                                    style: ts(21, w: FontWeight.w800, color: m.comesIn ? C.brand : C.red),
                                  ),
                                  const SizedBox(width: 12),
                                  Btn(
                                    icon: Icons.delete_outline,
                                    fg: C.red,
                                    width: 60,
                                    height: 54,
                                    onTap: () async {
                                      if (!await requireOwner(
                                        context,
                                        pos,
                                        tr(
                                          'حذف حركة من الصندوق للمالك فقط',
                                          'Supprimer un mouvement de caisse : propriétaire seulement',
                                        ),
                                      )) {
                                        return;
                                      }
                                      if (context.mounted &&
                                          await confirm(
                                            context,
                                            tr('حذف ${moveKinds[m.kind]}؟', 'Supprimer : ${moveKinds[m.kind]} ?'),
                                            tr(
                                              '${money(m.amount)} دج · ${m.note}',
                                              '${money(m.amount)} DA · ${m.note}',
                                            ),
                                            tr('حذف', 'Supprimer'),
                                          )) {
                                        pos.deleteMove(m);
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
