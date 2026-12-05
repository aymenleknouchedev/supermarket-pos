import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/theme.dart';
import 'state/pos.dart';
import 'ui/sale_screen.dart';
import 'update/updater.dart';

class PosApp extends StatelessWidget {
  const PosApp(this.pos, {super.key, this.updater});
  final Pos pos;

  /// Null where updates do not apply (development, tests, macOS).
  final Updater? updater;

  /// Smallest logical screen the layout is drawn for.
  static const design = Size(1366, 768);

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'نقطة البيع',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    supportedLocales: const [Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      fontFamily: 'Cairo',
      colorScheme: ColorScheme.fromSeed(seedColor: C.brand),
      splashFactory: NoSplash.splashFactory,
    ),
    // Draw at the design size and scale to whatever the touch screen is.
    builder: (context, child) {
      final media = MediaQuery.of(context);
      final screen = media.size;
      if (screen.isEmpty) return const SizedBox();
      final scale = min(screen.width / design.width, screen.height / design.height);
      final size = screen / scale;
      return FittedBox(
        fit: BoxFit.fill,
        child: SizedBox.fromSize(
          size: size,
          child: MediaQuery(
            data: media.copyWith(size: size, textScaler: TextScaler.noScaling),
            child: child!,
          ),
        ),
      );
    },
    home: SaleScreen(pos, updater: updater),
  );
}
