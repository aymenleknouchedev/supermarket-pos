import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'data/db.dart';
import 'state/pos.dart';
import 'update/updater.dart';

/// `flutter run --dart-define=WINDOWED=true` keeps a normal window while developing.
const windowed = bool.fromEnvironment('WINDOWED');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  final dir = await getApplicationSupportDirectory();
  await Directory(dir.path).create(recursive: true);
  final pos = Pos(Db.open(p.join(dir.path, 'pos.db')));

  const options = WindowOptions(
    size: PosApp.design,
    center: true,
    title: 'نقطة البيع',
    titleBarStyle: windowed ? TitleBarStyle.normal : TitleBarStyle.hidden,
  );
  windowManager.waitUntilReadyToShow(options, () async {
    if (!windowed) await windowManager.setFullScreen(true);
    await windowManager.show();
    await windowManager.focus();
  });

  Updater? updater;
  if (Platform.isWindows && buildNumber > 0) {
    updater = Updater(
      dir: Directory(p.join(dir.path, 'updates')),
      current: buildNumber,
      launch: (installer) async {
        pos.db.backup(p.join(dir.path, 'pos-before-update.db'));
        await Process.start(installer.path, [
          '/SILENT',
          '/SUPPRESSMSGBOXES',
          '/NORESTART',
          '/CLOSEAPPLICATIONS',
        ], mode: ProcessStartMode.detached);
        await windowManager.destroy();
      },
    );
    unawaited(updater.start());
  }

  runApp(PosApp(pos, updater: updater));
}
