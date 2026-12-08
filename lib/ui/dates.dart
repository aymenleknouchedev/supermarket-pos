import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'widgets.dart';
import '../core/i18n.dart';

/// What [askDate] returns when the date is taken away.
final noDate = DateTime(0);

/// Asks for a day as ddmmyy on the pad, or with one touch for the usual spans.
/// Returns null when closed, [noDate] for "no date".
Future<DateTime?> askDate(BuildContext context, String title, DateTime now, {DateTime? initial}) =>
    showModal<DateTime>(context, width: 900, height: 700, child: _DateBox(title, now, initial));

class _DateBox extends StatefulWidget {
  const _DateBox(this.title, this.now, this.initial);
  final String title;
  final DateTime now;
  final DateTime? initial;

  @override
  State<_DateBox> createState() => _DateBoxState();
}

class _DateBoxState extends State<_DateBox> {
  String digits = '';
  String? error;

  DateTime? get typed {
    if (digits.length != 6) return null;
    final day = int.parse(digits.substring(0, 2));
    final month = int.parse(digits.substring(2, 4));
    final year = 2000 + int.parse(digits.substring(4));
    final d = DateTime(year, month, day);
    return d.day == day && d.month == month ? d : null;
  }

  void _confirm() {
    final d = typed;
    if (d == null) {
      return setState(
        () => error = tr('اكتب اليوم والشهر والسنة: 6 أرقام', 'Écrivez jour, mois et année : 6 chiffres'),
      );
    }
    Navigator.pop(context, d);
  }

  DateTime _plus({int days = 0, int months = 0}) {
    final n = widget.now;
    return DateTime(n.year, n.month + months, n.day + days);
  }

  @override
  Widget build(BuildContext context) {
    String part(int from) => digits.length > from
        ? digits.substring(from, digits.length >= from + 2 ? from + 2 : digits.length).padRight(2, '_')
        : '__';
    final shown = '${part(0)} / ${part(2)} / 20${part(4)}';
    return BarcodeListener(
      onEnter: _confirm,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ModalHeader(
            widget.title,
            subtitle: widget.initial == null
                ? tr('يوم / شهر / سنة', 'Jour / mois / année')
                : tr('الحالي: ${dateLabel(widget.initial!)}', 'Actuelle : ${dateLabel(widget.initial!)}'),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        height: 84,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: C.dock, borderRadius: BorderRadius.circular(18)),
                        child: Text(
                          shown,
                          textDirection: TextDirection.ltr,
                          style: ts(38, w: FontWeight.w800, color: Colors.white),
                        ),
                      ),
                      SizedBox(
                        height: 30,
                        child: Center(
                          child: Text(error ?? '', style: ts(15, color: C.red)),
                        ),
                      ),
                      for (final (label, date) in [
                        (tr('بعد أسبوع', 'Dans une semaine'), _plus(days: 7)),
                        (tr('بعد شهر', 'Dans un mois'), _plus(months: 1)),
                        (tr('بعد 3 أشهر', 'Dans 3 mois'), _plus(months: 3)),
                        (tr('بعد 6 أشهر', 'Dans 6 mois'), _plus(months: 6)),
                        (tr('بعد سنة', 'Dans un an'), _plus(months: 12)),
                      ]) ...[
                        Btn(
                          label: '$label  ·  ${dateLabel(date)}',
                          height: 58,
                          size: 17,
                          onTap: () => Navigator.pop(context, date),
                        ),
                        const SizedBox(height: 8),
                      ],
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: Btn(
                              label: tr('بدون تاريخ', 'Sans date'),
                              height: 70,
                              fg: C.red,
                              onTap: () => Navigator.pop(context, noDate),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Btn(
                              label: tr('تأكيد', 'Valider'),
                              height: 70,
                              color: C.brand,
                              border: C.brand,
                              fg: Colors.white,
                              onTap: _confirm,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                SizedBox(
                  width: 380,
                  child: NumPad(
                    doubleZero: false,
                    onKey: (k) => setState(() {
                      error = null;
                      if (k == 'C') {
                        digits = '';
                      } else if (k == '⌫') {
                        if (digits.isNotEmpty) digits = digits.substring(0, digits.length - 1);
                      } else if (digits.length < 6) {
                        digits += k;
                      }
                    }),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String dateLabel(DateTime d) => '${d.day}/${d.month}/${d.year}';
