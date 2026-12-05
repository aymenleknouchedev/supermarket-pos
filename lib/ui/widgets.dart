import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../core/art.dart';
import '../core/theme.dart';
import '../data/models.dart';

/// Touch target that sinks a little while pressed. Never takes keyboard focus,
/// so a scanner's Enter cannot "press" it.
class Tap extends StatefulWidget {
  const Tap({super.key, required this.onTap, required this.child});
  final VoidCallback? onTap;
  final Widget child;

  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;

  void _set(bool v) {
    if (mounted && _down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: widget.onTap,
    onTapDown: widget.onTap == null ? null : (_) => _set(true),
    onTapUp: (_) => _set(false),
    onTapCancel: () => _set(false),
    child: Transform.translate(offset: Offset(0, _down ? 3 : 0), child: widget.child),
  );
}

class Btn extends StatelessWidget {
  const Btn({
    super.key,
    this.label,
    this.icon,
    required this.onTap,
    this.color = C.card,
    this.fg = C.ink,
    this.border = C.line,
    this.height = 64,
    this.width,
    this.size = 18,
    this.radius = 18,
  });

  final String? label;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color color;
  final Color fg;
  final Color border;
  final double height;
  final double? width;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    final text = on ? fg : C.muted;
    return Tap(
      onTap: onTap,
      child: Container(
        height: height,
        width: width,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: on ? color : C.line,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: on ? border : C.line, width: 1.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) Icon(icon, size: size + 8, color: text),
            if (icon != null && label != null) const SizedBox(width: 8),
            if (label != null)
              Flexible(
                child: Text(
                  label!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ts(size, color: text),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

BoxDecoration cardBox({Color color = C.card, double radius = 20, bool raised = false}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: C.line),
  boxShadow: raised ? const [BoxShadow(color: C.line, offset: Offset(0, 4))] : null,
);

class ProductArt extends StatelessWidget {
  const ProductArt(this.art, {super.key, this.size = 58});
  final String art;
  final double size;

  @override
  Widget build(BuildContext context) =>
      SvgPicture.string(productArt[art] ?? productArt['box']!, width: size, height: size);
}

class ArtBox extends StatelessWidget {
  const ArtBox(this.art, this.category, {super.key, this.size = 72});
  final String art;
  final String category;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: categoryOf(category).tint, borderRadius: BorderRadius.circular(size * .24)),
    child: ProductArt(art, size: size * .78),
  );
}

/// 3 x 4 number pad. Keys are 0-9, "00" and "⌫".
class NumPad extends StatelessWidget {
  const NumPad({super.key, required this.onKey, this.doubleZero = true});
  final ValueChanged<String> onKey;
  final bool doubleZero;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['7', '8', '9'],
      ['4', '5', '6'],
      ['1', '2', '3'],
      [doubleZero ? '00' : 'C', '0', '⌫'],
    ];
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Column(
        children: [
          for (final (i, row) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: 10),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (j, k) in row.indexed) ...[
                    if (j > 0) const SizedBox(width: 10),
                    Expanded(
                      child: Tap(
                        onTap: () => onKey(k),
                        child: Container(
                          key: ValueKey('key $k'),
                          alignment: Alignment.center,
                          decoration: cardBox(radius: 18, raised: true),
                          child: k == '⌫'
                              ? const Icon(Icons.backspace_outlined, size: 30, color: C.ink)
                              : Text(k, style: ts(30, w: FontWeight.w800, height: 1.1)),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Applies a number pad key to a string of digits.
String typeDigit(String value, String key, {int max = 7}) {
  if (key == 'C') return '';
  if (key == '⌫') return value.isEmpty ? '' : value.substring(0, value.length - 1);
  final next = value + key;
  if (next.length > max) return value;
  return value.isEmpty && next.startsWith('0') ? '' : next;
}

/// On-screen Arabic keyboard: the shop computer is used by touch.
class ArabicKeyboard extends StatelessWidget {
  const ArabicKeyboard({super.key, required this.controller, this.onChanged});
  final TextEditingController controller;
  final VoidCallback? onChanged;

  static const _rows = ['1234567890', 'ضصثقفغعهخحجد', 'شسيبلاتنمكطذ', 'ئءؤرىةوزظأإآ'];

  void _set(String v) {
    controller.value = TextEditingValue(
      text: v,
      selection: TextSelection.collapsed(offset: v.length),
    );
    onChanged?.call();
  }

  Widget _key(String label, VoidCallback onTap, {int flex = 1, Color color = C.card, IconData? icon}) => Expanded(
    flex: flex,
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: Tap(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: cardBox(color: color, radius: 12),
          child: icon != null ? Icon(icon, size: 28) : Text(label, style: ts(24, height: 1.2)),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final row in _rows)
        Expanded(
          child: Row(
            // The digit row reads 1 to 0 from the left, like any keyboard.
            textDirection: row.startsWith('1') ? TextDirection.ltr : null,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final ch in row.split('')) _key(ch, () => _set(controller.text + ch))],
          ),
        ),
      Expanded(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _key('مسح الكل', () => _set(''), flex: 2, color: C.line),
            _key('مسافة', () => _set('${controller.text} '), flex: 6),
            _key('.', () => _set('${controller.text}.')),
            _key(
              '',
              () {
                final t = controller.text;
                if (t.isNotEmpty) _set(t.substring(0, t.length - 1));
              },
              flex: 3,
              color: C.line,
              icon: Icons.backspace_outlined,
            ),
          ],
        ),
      ),
    ],
  );
}

/// Collects the keystrokes of a USB barcode scanner (digits/letters then Enter).
/// Physical keys are read so an Arabic or French layout does not garble codes.
class BarcodeListener extends StatefulWidget {
  const BarcodeListener({super.key, required this.onCode, required this.child});
  final ValueChanged<String> onCode;
  final Widget child;

  @override
  State<BarcodeListener> createState() => _BarcodeListenerState();
}

class _BarcodeListenerState extends State<BarcodeListener> {
  static const _maxGap = Duration(milliseconds: 120);
  static final Map<PhysicalKeyboardKey, String> _chars = _buildChars();

  static Map<PhysicalKeyboardKey, String> _buildChars() {
    const digits = [
      PhysicalKeyboardKey.digit0, PhysicalKeyboardKey.digit1, PhysicalKeyboardKey.digit2,
      PhysicalKeyboardKey.digit3, PhysicalKeyboardKey.digit4, PhysicalKeyboardKey.digit5,
      PhysicalKeyboardKey.digit6, PhysicalKeyboardKey.digit7, PhysicalKeyboardKey.digit8,
      PhysicalKeyboardKey.digit9, //
    ];
    const pad = [
      PhysicalKeyboardKey.numpad0, PhysicalKeyboardKey.numpad1, PhysicalKeyboardKey.numpad2,
      PhysicalKeyboardKey.numpad3, PhysicalKeyboardKey.numpad4, PhysicalKeyboardKey.numpad5,
      PhysicalKeyboardKey.numpad6, PhysicalKeyboardKey.numpad7, PhysicalKeyboardKey.numpad8,
      PhysicalKeyboardKey.numpad9, //
    ];
    return {
      for (var i = 0; i < 10; i++) ...{digits[i]: '$i', pad[i]: '$i'},
      // USB usage ids of A..Z are consecutive.
      for (var i = 0; i < 26; i++)
        PhysicalKeyboardKey.findKeyByCode(PhysicalKeyboardKey.keyA.usbHidUsage + i)!: String.fromCharCode(65 + i),
    };
  }

  final _buffer = StringBuffer();
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent e) {
    // Only the screen or popup on top listens.
    if (e is! KeyDownEvent || !(ModalRoute.of(context)?.isCurrent ?? true)) return false;
    if (e.timeStamp - _last > _maxGap) _buffer.clear();
    _last = e.timeStamp;
    if (e.physicalKey == PhysicalKeyboardKey.enter || e.physicalKey == PhysicalKeyboardKey.numpadEnter) {
      final code = _buffer.toString();
      _buffer.clear();
      if (code.length < 3) return false;
      widget.onCode(code);
      return true;
    }
    final ch = _chars[e.physicalKey];
    if (ch != null) _buffer.write(ch);
    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

Future<T?> showModal<T>(BuildContext context, {required double width, double? height, required Widget child}) =>
    showDialog<T>(
      context: context,
      barrierColor: C.dock.withValues(alpha: .78),
      builder: (_) => Dialog(
        backgroundColor: C.bg,
        insetPadding: const EdgeInsets.all(10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        child: SizedBox(
          width: width,
          height: height,
          child: Padding(padding: const EdgeInsets.all(18), child: child),
        ),
      ),
    );

class ModalHeader extends StatelessWidget {
  const ModalHeader(this.title, {super.key, this.subtitle, this.leading});
  final String title;
  final String? subtitle;
  final Widget? leading;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (leading != null) ...[leading!, const SizedBox(width: 14)],
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ts(24, w: FontWeight.w800),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: ts(15, w: FontWeight.w500, color: C.muted),
              ),
          ],
        ),
      ),
      Btn(icon: Icons.close, width: 64, onTap: () => Navigator.pop(context)),
    ],
  );
}

Future<bool> confirm(BuildContext context, String title, String message, String yes) async =>
    await showModal<bool>(
      context,
      width: 520,
      child: Builder(
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: ts(24, w: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(
              message,
              style: ts(17, w: FontWeight.w500, color: C.muted),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: Btn(label: 'رجوع', height: 76, onTap: () => Navigator.pop(context, false)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Btn(
                    label: yes,
                    height: 76,
                    color: C.red,
                    border: C.red,
                    fg: Colors.white,
                    onTap: () => Navigator.pop(context, true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ) ??
    false;
