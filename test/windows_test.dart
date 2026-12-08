// Runs only on the Windows build machine, against a test printer that writes to
// a file, to prove the calls into Windows themselves.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:supermarket_pos/devices/printer.dart';
import 'package:supermarket_pos/devices/sounds.dart';

void main() {
  final name = Platform.environment['POS_TEST_PRINTER'];
  final output = Platform.environment['POS_TEST_FILE'];

  test('Windows lists the printer and passes raw bytes to it', () async {
    final printer = WindowsPrinter();
    expect(printer.list(), contains(name));
    final data = Uint8List.fromList([0x1B, 0x40, ...List.generate(4000, (i) => i % 256), 0x1D, 0x56, 66, 0]);
    await printer.send(name!, data);
    final file = File(output!);
    for (var i = 0; i < 60 && (!file.existsSync() || file.lengthSync() < data.length); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(file.readAsBytesSync(), data);
  }, skip: name == null);

  test('Windows accepts the sounds', () async {
    final dir = await Directory.systemTemp.createTemp('pos-sounds');
    (await SystemSounds.create(dir.path)).sold();
  }, skip: name == null);
}
