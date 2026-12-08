import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:window_manager/window_manager.dart';

import 'app.dart';
import 'data/db.dart';
import 'core/license.dart';
import 'devices/machine.dart';
import 'devices/printer.dart';
import 'devices/sounds.dart';
import 'state/activation.dart';
import 'state/pos.dart';
import 'update/updater.dart';
import 'core/i18n.dart';

/// `flutter run --dart-define=WINDOWED=true` keeps a normal window while developing.
const windowed = bool.fromEnvironment('WINDOWED');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();

  final dir = await getApplicationSupportDirectory();
  await Directory(dir.path).create(recursive: true);
  final documents = await getApplicationDocumentsDirectory();
  final pos = Pos(
    Db.open(p.join(dir.path, 'pos.db')),
    printer: Printer.system(),
    sounds: await SystemSounds.create(dir.path),
    backupFolder: Directory(p.join(documents.path, 'SupermarketPOS-Backups')),
  );

  final options = WindowOptions(
    size: PosApp.design,
    center: true,
    title: tr('نقطة البيع', 'Caisse'),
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

  // Windows releases ask the licence server; each computer needs the owner's approval.
  final activation = Platform.isWindows && buildNumber > 0
      ? (Activation(
          pos,
          machine: machineCode(machineParts()),
          client: HttpLicenceClient(licenseServer),
          version: '1.0.$buildNumber',
          computer: Platform.localHostname,
        )..start())
      : null;

  pos.log('app', tr('تشغيل البرنامج', 'Démarrage du programme'));
  runApp(PosApp(pos, updater: updater, activation: activation));

  // One copy a day: soon after starting, and again past midnight if left on.
  Timer(const Duration(seconds: 5), pos.backup);
  Timer.periodic(const Duration(minutes: 30), (_) => pos.backup());
}
