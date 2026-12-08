import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../devices/receipt.dart';
import '../state/pos.dart';
import '../update/updater.dart';
import 'dialogs.dart';
import 'forms.dart';
import 'pin.dart';
import 'widgets.dart';
import '../core/i18n.dart';
import 'products.dart' show Choice;

/// Behind the owner's PIN.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen(this.pos, {super.key, this.updater});
  final Pos pos;
  final Updater? updater;

  Future<void> _morning(BuildContext context) async {
    final amount = await askNumber(
      context,
      title: tr('صندوق الصباح', 'Caisse du matin'),
      label: tr('المبلغ (دج)', 'Montant (DA)'),
      action: tr('حفظ', 'Enregistrer'),
      allowZero: true,
    );
    if (amount != null) pos.setMorningCash(amount);
  }

  Future<void> _text(BuildContext context, String key, String title) async {
    final value = await askText(context, title, pos.text(key));
    if (value != null) pos.set(key, value);
  }

  Widget _section(String title, List<Widget> children) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: cardBox(radius: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: ts(19, w: FontWeight.w800)),
        for (final c in children) ...[const SizedBox(height: 10), c],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: ListenableBuilder(
      listenable: pos,
      builder: (context, _) {
        final printers = pos.printer.list();
        final chosen = pos.text('printer');
        final limit = pos.number('lowLimit', 10);
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(tr('الإعدادات', 'Réglages')),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            _section('اللغة · Langue', [
                              Row(
                                children: [
                                  for (final (i, e) in languages.entries.indexed) ...[
                                    if (i > 0) const SizedBox(width: 10),
                                    Expanded(child: Choice(e.value, lang == e.key, () => pos.set('lang', e.key))),
                                  ],
                                ],
                              ),
                            ]),
                            _section(tr('الصندوق', 'Caisse'), [
                              ValueBox(
                                tr('صندوق الصباح لهذا اليوم', 'Caisse du matin pour aujourd’hui'),
                                tr(
                                  '${money(pos.db.morningCash(pos.now()))} دج',
                                  '${money(pos.db.morningCash(pos.now()))} DA',
                                ),
                                onTap: () => _morning(context),
                              ),
                            ]),
                            _section(tr('رمز المالك', 'Code propriétaire'), [
                              Btn(
                                label: tr('تغيير الرمز (5 أرقام)', 'Changer le code (5 chiffres)'),
                                icon: Icons.password,
                                onTap: () => createPin(context, pos),
                              ),
                            ]),
                            _section(tr('معلومات المحل على التذكرة', 'Infos du magasin sur le ticket'), [
                              ValueBox(
                                tr('اسم المحل', 'Nom du magasin'),
                                pos.text('shopName'),
                                onTap: () => _text(context, 'shopName', tr('اسم المحل', 'Nom du magasin')),
                              ),
                              ValueBox(
                                tr('الهاتف', 'Téléphone'),
                                pos.text('shopPhone'),
                                onTap: () => _text(context, 'shopPhone', tr('هاتف المحل', 'Téléphone du magasin')),
                              ),
                              ValueBox(
                                tr('العنوان', 'Adresse'),
                                pos.text('shopAddress'),
                                onTap: () => _text(context, 'shopAddress', tr('عنوان المحل', 'Adresse du magasin')),
                              ),
                            ]),
                            _section(tr('الموردون', 'Fournisseurs'), [
                              for (final s in pos.suppliers)
                                Row(
                                  children: [
                                    Expanded(
                                      child: Btn(
                                        label: '${s.name}   ${s.phone}',
                                        onTap: () => editSupplier(context, pos, s),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Btn(
                                      icon: Icons.delete_outline,
                                      fg: C.red,
                                      width: 64,
                                      onTap: () async {
                                        if (await confirm(
                                          context,
                                          tr('حذف المورّد ${s.name}؟', 'Supprimer le fournisseur ${s.name} ?'),
                                          tr('منتجاته تبقى دون مورّد.', 'Ses produits resteront sans fournisseur.'),
                                          tr('حذف', 'Supprimer'),
                                        )) {
                                          pos.deleteSupplier(s.id!);
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              Btn(
                                label: tr('مورّد جديد', 'Nouveau fournisseur'),
                                icon: Icons.add,
                                onTap: () => editSupplier(context, pos),
                              ),
                            ]),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            _section(tr('طابعة التذاكر 80mm', 'Imprimante tickets 80mm'), [
                              if (printers.isEmpty)
                                Text(
                                  tr(
                                    'لم يُعثر على طابعة. ثبّت الطابعة في ويندوز أولاً.',
                                    'Aucune imprimante trouvée. Installez d’abord l’imprimante dans Windows.',
                                  ),
                                  style: ts(15, color: C.muted),
                                ),
                              for (final name in printers)
                                Btn(
                                  label: name,
                                  icon: name == chosen ? Icons.radio_button_checked : Icons.radio_button_off,
                                  color: name == chosen ? C.tag : C.card,
                                  onTap: () => pos.set('printer', name),
                                ),
                              Btn(
                                label: tr('طباعة تجربة', 'Impression test'),
                                icon: Icons.print,
                                onTap: chosen.isEmpty
                                    ? null
                                    : () async {
                                        final ok = await pos.printDoc(testReceipt(pos.shop));
                                        if (context.mounted) {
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
                              CheckRow(
                                tr(
                                  'طباعة التذكرة تلقائياً عند الدفع',
                                  'Imprimer le ticket automatiquement au paiement',
                                ),
                                pos.flag('autoPrint', true),
                                onTap: () => pos.set('autoPrint', !pos.flag('autoPrint', true)),
                              ),
                              CheckRow(
                                tr('فتح درج النقود عند الدفع', 'Ouvrir le tiroir-caisse au paiement'),
                                pos.flag('drawer', false),
                                onTap: () => pos.set('drawer', !pos.flag('drawer', false)),
                              ),
                            ]),
                            _section(tr('البيع', 'Vente'), [
                              CheckRow(
                                tr('الأصوات', 'Sons'),
                                pos.flag('sounds', true),
                                onTap: () {
                                  pos.set('sounds', !pos.flag('sounds', true));
                                  pos.sounds.scanned();
                                },
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      tr('حد النواقص: أقل من $limit', 'Seuil des manquants : moins de $limit'),
                                      style: ts(17),
                                    ),
                                  ),
                                  Btn(
                                    icon: Icons.remove,
                                    width: 70,
                                    onTap: limit > 1 ? () => pos.set('lowLimit', limit - 1) : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Btn(icon: Icons.add, width: 70, onTap: () => pos.set('lowLimit', limit + 1)),
                                ],
                              ),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      tr(
                                        'تنبيه الصلاحية قبل ${pos.number('expiryDays', 7)} يوم',
                                        'Alerte péremption ${pos.number('expiryDays', 7)} jours avant',
                                      ),
                                      style: ts(17),
                                    ),
                                  ),
                                  Btn(
                                    icon: Icons.remove,
                                    width: 70,
                                    onTap: pos.number('expiryDays', 7) > 0
                                        ? () => pos.set('expiryDays', pos.number('expiryDays', 7) - 1)
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  Btn(
                                    icon: Icons.add,
                                    width: 70,
                                    onTap: () => pos.set('expiryDays', pos.number('expiryDays', 7) + 1),
                                  ),
                                ],
                              ),
                            ]),
                            if (pos.backups != null)
                              _section(tr('النسخ الاحتياطي', 'Sauvegarde'), [
                                Text(
                                  tr(
                                    'تُحفظ نسخة تلقائياً كل يوم، وعند إغلاق البرنامج. تبقى آخر ${pos.backups!.keep} يوماً.',
                                    'Une copie est enregistrée chaque jour et à la fermeture du programme. Les ${pos.backups!.keep} derniers jours sont gardés.',
                                  ),
                                  style: ts(15, color: C.muted),
                                ),
                                Text(pos.backups!.folder.path, textDirection: TextDirection.ltr, style: ts(13)),
                                Text(
                                  pos.db.setting('backupError') != null
                                      ? tr('فشلت آخر محاولة', 'La dernière tentative a échoué')
                                      : pos.number('backupAt', 0) == 0
                                      ? tr('لا توجد نسخة بعد', 'Aucune copie pour le moment')
                                      : tr(
                                          'آخر نسخة: ${stampText(DateTime.fromMillisecondsSinceEpoch(pos.number('backupAt', 0)))}',
                                          'Dernière copie : ${stampText(DateTime.fromMillisecondsSinceEpoch(pos.number('backupAt', 0)))}',
                                        ),
                                  style: ts(16, color: pos.db.setting('backupError') != null ? C.red : C.ink),
                                ),
                                Btn(
                                  label: tr('نسخ الآن', 'Sauvegarder maintenant'),
                                  icon: Icons.save_alt,
                                  onTap: () {
                                    final ok = pos.backup(force: true);
                                    toast(
                                      context,
                                      ok
                                          ? tr('حُفظت النسخة', 'Copie enregistrée')
                                          : tr('تعذّر حفظ النسخة', 'Impossible d’enregistrer la copie'),
                                      error: !ok,
                                    );
                                  },
                                ),
                              ]),
                            if (pos.products.any((p) => p.demo))
                              _section(tr('المنتجات التجريبية', 'Produits d’exemple'), [
                                Btn(
                                  label: tr('حذف المنتجات التجريبية', 'Supprimer les produits d’exemple'),
                                  fg: C.red,
                                  onTap: () async {
                                    if (await confirm(
                                      context,
                                      tr('حذف المنتجات التجريبية؟', 'Supprimer les produits d’exemple ?'),
                                      tr(
                                        'تُحذف المنتجات التي جاءت كمثال. منتجاتك تبقى.',
                                        'Les produits fournis en exemple sont supprimés. Vos produits restent.',
                                      ),
                                      tr('حذف', 'Supprimer'),
                                    )) {
                                      pos.deleteDemoProducts();
                                    }
                                  },
                                ),
                              ]),
                            if (updater != null) _section(tr('التحديثات', 'Mises à jour'), [UpdateRow(updater!)]),
                          ],
                        ),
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
