import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../state/pos.dart';
import 'widgets.dart';
import '../core/i18n.dart';

/// Wrong tries before the pad locks for a moment.
const _tries = 5;
const _wait = Duration(seconds: 30);
int _wrong = 0;
DateTime? _lockedUntil;

/// Asks for the owner's PIN. The very first time it creates one.
Future<bool> requireOwner(BuildContext context, Pos pos, String reason) async {
  if (!pos.hasPin) return createPin(context, pos);
  final result = await showModal<String>(context, width: 460, height: 730, child: _Enter(pos, reason));
  if (result == 'ok') {
    pos.log('owner', tr('دخول المالك: $reason', 'Accès propriétaire : $reason'));
    return true;
  }
  if (result == 'forgot' && context.mounted) {
    final recovered = await _askDigits(
      context,
      tr('رمز الاسترجاع', 'Code de secours'),
      tr('الأرقام الثمانية التي كتبتها', 'Les huit chiffres que vous avez notés'),
      8,
    );
    if (recovered == null || !context.mounted) return false;
    if (pos.checkRecovery(recovered)) return createPin(context, pos);
    toast(context, tr('رمز الاسترجاع غير صحيح', 'Code de secours incorrect'), error: true);
  }
  return false;
}

Future<bool> createPin(BuildContext context, Pos pos) async {
  final first = await _askDigits(
    context,
    tr('رمز المالك الجديد', 'Nouveau code propriétaire'),
    tr('اختر 5 أرقام', 'Choisissez 5 chiffres'),
    5,
  );
  if (first == null || !context.mounted) return false;
  final second = await _askDigits(context, tr('أعد كتابة الرمز', 'Répétez le code'), tr('للتأكد', 'Pour confirmer'), 5);
  if (second == null || !context.mounted) return false;
  if (first != second) {
    toast(context, tr('الرمزان مختلفان، حاول من جديد', 'Les deux codes diffèrent, réessayez'), error: true);
    return false;
  }
  final recovery = pos.setPin(first);
  await showModal<void>(
    context,
    width: 560,
    // Takes scans and ignores them: the code is shown only once.
    child: BarcodeListener(
      onCode: (_) {},
      child: Builder(
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr('اكتب رمز الاسترجاع واحفظه', 'Notez le code de secours et gardez-le'),
              textAlign: TextAlign.center,
              style: ts(24, w: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              tr(
                'هو الوسيلة الوحيدة إذا نسيت رمز المالك. لن يظهر مرة أخرى.',
                'C’est le seul moyen si vous oubliez le code propriétaire. Il ne s’affichera plus.',
              ),
              textAlign: TextAlign.center,
              style: ts(16, color: C.muted),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(vertical: 10),
              decoration: BoxDecoration(color: C.tag, borderRadius: BorderRadius.circular(18)),
              child: Text(
                recovery,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: ts(48, w: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 16),
            Btn(
              label: tr('كتبته', 'C’est noté'),
              height: 76,
              color: C.brand,
              border: C.brand,
              fg: Colors.white,
              onTap: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );
  return true;
}

Future<String?> _askDigits(BuildContext context, String title, String hint, int length) =>
    showModal<String>(context, width: 460, height: 700, child: _Digits(title, hint, length));

class _Dots extends StatelessWidget {
  const _Dots(this.filled, this.length);
  final int filled;
  final int length;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    textDirection: TextDirection.ltr,
    children: [
      for (var i = 0; i < length; i++)
        Container(
          width: 30,
          height: 30,
          margin: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < filled ? C.brand : null,
            border: Border.all(color: C.brand, width: 2.5),
          ),
        ),
    ],
  );
}

class _Digits extends StatefulWidget {
  const _Digits(this.title, this.hint, this.length);
  final String title;
  final String hint;
  final int length;

  @override
  State<_Digits> createState() => _DigitsState();
}

class _DigitsState extends State<_Digits> {
  String value = '';

  void _key(String k) {
    if (value.length == widget.length && k != '⌫' && k != 'C') return;
    setState(
      () =>
          value = k == 'C' ? '' : (k == '⌫' ? (value.isEmpty ? '' : value.substring(0, value.length - 1)) : value + k),
    );
    if (value.length == widget.length) Navigator.pop(context, value);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ModalHeader(widget.title, subtitle: widget.hint),
      const SizedBox(height: 22),
      _Dots(value.length, widget.length),
      const SizedBox(height: 22),
      Expanded(child: NumPad(doubleZero: false, onKey: _key)),
    ],
  );
}

class _Enter extends StatefulWidget {
  const _Enter(this.pos, this.reason);
  final Pos pos;
  final String reason;

  @override
  State<_Enter> createState() => _EnterState();
}

class _EnterState extends State<_Enter> {
  String value = '';
  String error = '';

  void _key(String k) {
    final now = widget.pos.now();
    if (_lockedUntil != null && now.isBefore(_lockedUntil!)) {
      setState(
        () => error = tr(
          'انتظر ${_lockedUntil!.difference(now).inSeconds + 1} ثانية',
          'Attendez ${_lockedUntil!.difference(now).inSeconds + 1} secondes',
        ),
      );
      return;
    }
    setState(() {
      error = '';
      if (k == 'C') {
        value = '';
      } else if (k == '⌫') {
        if (value.isNotEmpty) value = value.substring(0, value.length - 1);
      } else if (value.length < 5) {
        value += k;
      }
    });
    if (value.length < 5) return;
    if (widget.pos.checkPin(value)) {
      _wrong = 0;
      Navigator.pop(context, 'ok');
      return;
    }
    widget.pos.sounds.error();
    if (++_wrong >= _tries) {
      _wrong = 0;
      _lockedUntil = now.add(_wait);
    }
    setState(() {
      value = '';
      error = tr('الرمز غير صحيح', 'Code incorrect');
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      ModalHeader(tr('رمز المالك', 'Code propriétaire'), subtitle: widget.reason),
      const SizedBox(height: 18),
      _Dots(value.length, 5),
      SizedBox(
        height: 32,
        child: Center(
          child: Text(error, style: ts(16, color: C.red)),
        ),
      ),
      Expanded(child: NumPad(doubleZero: false, onKey: _key)),
      const SizedBox(height: 10),
      Btn(
        label: tr('نسيت الرمز؟', 'Code oublié ?'),
        height: 52,
        size: 15,
        onTap: () => Navigator.pop(context, 'forgot'),
      ),
    ],
  );
}
