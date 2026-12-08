import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/models.dart';
import '../devices/receipt.dart';
import '../state/pos.dart';
import 'dialogs.dart';
import 'pin.dart';
import 'products.dart';
import 'widgets.dart';
import '../core/i18n.dart';

/// Who owes what. Anyone records a payment; deleting a customer is the owner's.
class CreditScreen extends StatefulWidget {
  const CreditScreen(this.pos, {super.key});
  final Pos pos;

  @override
  State<CreditScreen> createState() => _CreditScreenState();
}

class _CreditScreenState extends State<CreditScreen> {
  final query = TextEditingController();

  Pos get pos => widget.pos;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: C.bg,
    body: ListenableBuilder(
      listenable: pos,
      builder: (context, _) {
        final q = query.text.trim();
        final list = [
          for (final c in pos.customers)
            if (q.isEmpty || c.name.contains(q) || c.phone.contains(q)) c,
        ];
        return Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PageHeader(
                tr('الكريدي', 'Crédit'),
                actions: [
                  Btn(
                    label: q.isEmpty ? tr('بحث', 'Rechercher') : q,
                    icon: Icons.search,
                    width: 200,
                    onTap: () => typeQuery(context, query, () => setState(() {})),
                  ),
                  if (q.isNotEmpty) Btn(icon: Icons.close, width: 64, onTap: () => setState(query.clear)),
                  Btn(
                    label: tr('زبون جديد', 'Nouveau client'),
                    icon: Icons.person_add_alt_1,
                    width: 190,
                    color: C.brand,
                    border: C.brand,
                    fg: Colors.white,
                    onTap: () => editCustomer(context, pos),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                tr(
                  'مجموع الديون عند الزبائن: ${money(pos.totalDebt)} دج',
                  'Total des dettes clients : ${money(pos.totalDebt)} DA',
                ),
                style: ts(20, w: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Text(
                          pos.customers.isEmpty
                              ? tr('لا يوجد زبائن بالدين بعد', 'Aucun client à crédit pour le moment')
                              : tr('لا نتيجة', 'Aucun résultat'),
                          style: ts(20, color: C.muted),
                        ),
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
  );

  Widget _row(Customer c) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Tap(
      onTap: () => showCustomer(context, pos, c.id!),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: cardBox(radius: 18),
        child: Row(
          children: [
            Expanded(
              child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: ts(21)),
            ),
            SizedBox(
              width: 200,
              child: Text(
                c.phone,
                textDirection: TextDirection.ltr,
                style: ts(18, color: C.muted),
              ),
            ),
            SizedBox(
              width: 200,
              child: Text(
                c.balance > 0 ? tr('عليه ${money(c.balance)} دج', 'Doit ${money(c.balance)} DA') : tr('خالص', 'Soldé'),
                style: ts(21, w: FontWeight.w800, color: c.balance > 0 ? C.red : C.brand),
              ),
            ),
            Btn(
              label: tr('تسديد', 'Payer'),
              icon: Icons.payments_outlined,
              width: 150,
              height: 60,
              onTap: c.balance > 0 ? () => payBack(context, pos, c) : null,
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> payBack(BuildContext context, Pos pos, Customer c) async {
  final amount = await askNumber(
    context,
    title: tr('تسديد: ${c.name} (عليه ${money(c.balance)} دج)', 'Paiement : ${c.name} (doit ${money(c.balance)} DA)'),
    label: tr('المبلغ المدفوع (دج)', 'Montant payé (DA)'),
    action: tr('تسجيل الدفع', 'Enregistrer le paiement'),
  );
  if (amount == null || !context.mounted) return;
  if (amount > c.balance) {
    toast(
      context,
      tr('المبلغ أكبر مما عليه (${money(c.balance)} دج)', 'Montant supérieur à la dette (${money(c.balance)} DA)'),
      error: true,
    );
    return;
  }
  pos.payDebt(c, amount);
  toast(context, tr('سُجّل تسديد ${money(amount)} دج', 'Paiement de ${money(amount)} DA enregistré'));
}

/// One customer's account: what they took and what they paid back.
Future<void> showCustomer(BuildContext context, Pos pos, int id) => showModal<void>(
  context,
  width: 1100,
  height: 720,
  child: ListenableBuilder(
    listenable: pos,
    builder: (context, _) {
      final c = pos.customer(id);
      if (c == null) return const SizedBox();
      final history = pos.db.customerHistory(id);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ModalHeader(c.name, subtitle: c.phone.isEmpty ? null : c.phone),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(color: C.tag, borderRadius: BorderRadius.circular(18)),
            child: Text(
              c.balance > 0
                  ? tr('الباقي عليه: ${money(c.balance)} دج', 'Reste à payer : ${money(c.balance)} DA')
                  : tr('لا شيء عليه', 'Ne doit rien'),
              textAlign: TextAlign.center,
              style: ts(30, w: FontWeight.w800, color: C.accentInk),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: history.isEmpty
                ? Center(
                    child: Text(tr('لا توجد حركات', 'Aucun mouvement'), style: ts(18, color: C.muted)),
                  )
                : ListView(
                    children: [
                      for (final h in history.reversed)
                        Container(
                          height: 58,
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: cardBox(radius: 14),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 200,
                                child: Text(
                                  '${h.at.day}/${h.at.month}/${h.at.year}  ${clockText(h.at)}',
                                  style: ts(16, color: C.muted),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  h.amount > 0
                                      ? tr(
                                          'شراء فاتورة ${1000 + h.sale!}: ${pos.db.saleLines(h.sale!).map((l) => l.name).join('، ')}',
                                          'Achat ticket ${1000 + h.sale!} : ${pos.db.saleLines(h.sale!).map((l) => l.name).join(', ')}',
                                        )
                                      : tr('تسديد', 'Payer'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: ts(16),
                                ),
                              ),
                              Text(
                                tr(
                                  '${h.amount > 0 ? '+' : '−'}${money(h.amount.abs())} دج',
                                  '${h.amount > 0 ? '+' : '−'}${money(h.amount.abs())} DA',
                                ),
                                style: ts(19, w: FontWeight.w800, color: h.amount > 0 ? C.red : C.brand),
                              ),
                            ],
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
                  label: tr('تسديد', 'Payer'),
                  icon: Icons.payments_outlined,
                  height: 70,
                  color: C.brand,
                  border: C.brand,
                  fg: Colors.white,
                  onTap: c.balance > 0 ? () => payBack(context, pos, c) : null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Btn(
                  label: tr('طباعة الكشف', 'Imprimer le relevé'),
                  icon: Icons.print,
                  height: 70,
                  onTap: () async {
                    final ok = await pos.printDoc(statementReceipt(pos.shop, c, history, pos.now()));
                    if (!ok && context.mounted) {
                      toast(context, pos.printError ?? tr('تعذّرت الطباعة', 'Impression impossible'), error: true);
                    }
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Btn(
                  label: tr('تعديل', 'Modifier'),
                  icon: Icons.edit,
                  height: 70,
                  onTap: () => editCustomer(context, pos, c),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Btn(
                  label: tr('حذف', 'Supprimer'),
                  icon: Icons.delete_outline,
                  fg: C.red,
                  height: 70,
                  onTap: c.balance != 0
                      ? null
                      : () async {
                          if (!await requireOwner(
                                context,
                                pos,
                                tr('حذف زبون للمالك فقط', 'Supprimer un client : propriétaire seulement'),
                              ) ||
                              !context.mounted) {
                            return;
                          }
                          if (await confirm(
                            context,
                            tr('حذف ${c.name}؟', 'Supprimer ${c.name} ?'),
                            tr('يبقى ما سبق في السجلات.', 'L’historique reste dans les registres.'),
                            tr('حذف', 'Supprimer'),
                          )) {
                            pos.deleteCustomer(c);
                            if (context.mounted) Navigator.pop(context);
                          }
                        },
                ),
              ),
            ],
          ),
        ],
      );
    },
  ),
);

/// Chooses who a bill goes on. Returns null when closed.
Future<Customer?> pickCustomer(BuildContext context, Pos pos, int total) =>
    showModal<Customer>(context, width: 900, height: 720, child: _Picker(pos, total));

class _Picker extends StatefulWidget {
  const _Picker(this.pos, this.total);
  final Pos pos;
  final int total;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pos = widget.pos;
    final q = query.text.trim();
    final list = [
      for (final c in pos.customers)
        if (q.isEmpty || c.name.contains(q) || c.phone.contains(q)) c,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ModalHeader(
          tr('بيع بالدين', 'Vente à crédit'),
          subtitle: tr(
            'الفاتورة: ${money(widget.total)} دج · على من؟',
            'Ticket : ${money(widget.total)} DA · pour qui ?',
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Btn(
                label: q.isEmpty ? tr('بحث بالاسم', 'Rechercher par nom') : q,
                icon: Icons.search,
                onTap: () => typeQuery(context, query, () => setState(() {})),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Btn(
                label: tr('زبون جديد', 'Nouveau client'),
                icon: Icons.person_add_alt_1,
                color: C.brand,
                border: C.brand,
                fg: Colors.white,
                onTap: () async {
                  final id = await editCustomer(context, pos);
                  if (id != null && context.mounted) Navigator.pop(context, pos.customer(id));
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Text(
                    tr('لا يوجد زبائن، أضف زبوناً جديداً', 'Aucun client, ajoutez-en un nouveau'),
                    style: ts(19, color: C.muted),
                  ),
                )
              : ListView(
                  children: [
                    for (final c in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Tap(
                          onTap: () => Navigator.pop(context, c),
                          child: Container(
                            height: 70,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: cardBox(radius: 16),
                            child: Row(
                              children: [
                                Expanded(child: Text(c.name, maxLines: 1, style: ts(20))),
                                Text(
                                  c.phone,
                                  textDirection: TextDirection.ltr,
                                  style: ts(16, color: C.muted),
                                ),
                                const SizedBox(width: 18),
                                SizedBox(
                                  width: 170,
                                  child: Text(
                                    c.balance > 0
                                        ? tr('عليه ${money(c.balance)}', 'Doit ${money(c.balance)}')
                                        : tr('خالص', 'Soldé'),
                                    textAlign: TextAlign.end,
                                    style: ts(18, w: FontWeight.w800, color: c.balance > 0 ? C.red : C.brand),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}

Future<int?> editCustomer(BuildContext context, Pos pos, [Customer? customer]) =>
    showModal<int>(context, width: 1100, height: 700, child: _CustomerForm(pos, customer));

class _CustomerForm extends StatefulWidget {
  const _CustomerForm(this.pos, this.customer);
  final Pos pos;
  final Customer? customer;

  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  late final name = TextEditingController(text: widget.customer?.name ?? '');
  late String phone = widget.customer?.phone ?? '';
  bool onPhone = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  void _save() {
    if (name.text.trim().isEmpty) return setState(() => error = tr('اكتب اسم الزبون', 'Écrivez le nom du client'));
    Navigator.pop(
      context,
      widget.pos.saveCustomer(Customer(id: widget.customer?.id, name: name.text.trim(), phone: phone)),
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ModalHeader(
        widget.customer == null ? tr('زبون جديد', 'Nouveau client') : tr('تعديل الزبون', 'Modifier le client'),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: TextBox(
              controller: name,
              hint: tr('اسم الزبون', 'Nom du client'),
              onTap: () => setState(() => onPhone = false),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: ValueBox(
              tr('الهاتف (اختياري)', 'Téléphone (facultatif)'),
              phone,
              on: onPhone,
              onTap: () {
                FocusManager.instance.primaryFocus?.unfocus();
                setState(() => onPhone = true);
              },
            ),
          ),
          const SizedBox(width: 10),
          Btn(
            label: tr('حفظ', 'Enregistrer'),
            width: 150,
            height: 64,
            color: C.brand,
            border: C.brand,
            fg: Colors.white,
            onTap: _save,
          ),
        ],
      ),
      SizedBox(
        height: 30,
        child: Center(
          child: Text(error ?? '', style: ts(15, color: C.red)),
        ),
      ),
      Expanded(
        child: onPhone
            ? Center(
                child: SizedBox(
                  width: 460,
                  child: NumPad(
                    doubleZero: false,
                    onKey: (k) => setState(() {
                      if (k == 'C') {
                        phone = '';
                      } else if (k == '⌫') {
                        if (phone.isNotEmpty) phone = phone.substring(0, phone.length - 1);
                      } else if (phone.length < 15) {
                        phone += k;
                      }
                    }),
                  ),
                ),
              )
            : ArabicKeyboard(controller: name),
      ),
    ],
  );
}
