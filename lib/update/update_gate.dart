import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../state/pos.dart';
import '../ui/widgets.dart';
import 'updater.dart';
import '../core/i18n.dart';

/// Time the total of the last sale stays visible before an update covers it.
const changeTime = Duration(seconds: 45);

/// An update never interrupts a customer: it waits for an empty bill.
bool updateBlocks(Pos pos, Updater? updater) {
  if (updater == null || !updater.mustUpdate || pos.hasOpenBills) return false;
  final paid = pos.paid;
  return paid == null || pos.now().difference(paid.at) >= changeTime;
}

class UpdateGate extends StatefulWidget {
  const UpdateGate(this.pos, this.updater, {super.key});
  final Pos pos;
  final Updater updater;

  @override
  State<UpdateGate> createState() => _UpdateGateState();
}

class _UpdateGateState extends State<UpdateGate> {
  late final Timer _tick;
  bool installing = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick.cancel();
    super.dispose();
  }

  Future<void> _install() async {
    setState(() => installing = true);
    await widget.updater.install();
    // Still here: the installer did not take over.
    if (mounted) setState(() => installing = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.pos, widget.updater]),
    builder: (context, _) {
      if (!updateBlocks(widget.pos, widget.updater)) return const SizedBox.shrink();
      final u = widget.updater;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: C.dock.withValues(alpha: .96),
          child: Center(
            child: Container(
              width: 620,
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(32)),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.system_update_alt, size: 84, color: C.brand),
                  const SizedBox(height: 10),
                  Text(
                    tr('يوجد تحديث جديد', 'Nouvelle mise à jour'),
                    textAlign: TextAlign.center,
                    style: ts(32, w: FontWeight.w800),
                  ),
                  Text(
                    tr(
                      'يجب تثبيته للمتابعة. تم تنزيله، ولا يحتاج إنترنت الآن.\nسلعك ومبيعاتك تبقى كما هي.',
                      'Elle doit être installée pour continuer. Elle est téléchargée, Internet n’est plus nécessaire.\nVos produits et vos ventes restent intacts.',
                    ),
                    textAlign: TextAlign.center,
                    style: ts(18, w: FontWeight.w500, color: C.muted, height: 1.8),
                  ),
                  Text(
                    tr('الإصدار 1.0.${u.ready}', 'Version 1.0.${u.ready}'),
                    textAlign: TextAlign.center,
                    style: ts(15, color: C.muted),
                  ),
                  const SizedBox(height: 22),
                  Btn(
                    label: installing ? tr('جاري التثبيت…', 'Installation…') : tr('تحديث الآن', 'Mettre à jour'),
                    height: 90,
                    size: 28,
                    color: C.accent,
                    border: C.accent,
                    fg: C.accentInk,
                    onTap: installing ? null : _install,
                  ),
                  if (u.canSkip && !installing) ...[
                    const SizedBox(height: 14),
                    Text(
                      tr('تعذّر التثبيت أكثر من مرة.', 'L’installation a échoué plusieurs fois.'),
                      textAlign: TextAlign.center,
                      style: ts(15, color: C.red),
                    ),
                    const SizedBox(height: 8),
                    Btn(
                      label: tr('متابعة البيع مؤقتاً', 'Continuer la vente pour l’instant'),
                      height: 66,
                      onTap: u.skip,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}
