import 'dart:convert';
import 'dart:typed_data';

import 'package:ed25519_edwards/ed25519_edwards.dart' as ed;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supermarket_pos/app.dart';
import 'package:supermarket_pos/core/license.dart';
import 'package:supermarket_pos/data/db.dart';
import 'package:supermarket_pos/data/models.dart';
import 'package:supermarket_pos/devices/machine.dart';
import 'package:supermarket_pos/state/activation.dart';
import 'package:supermarket_pos/state/pos.dart';
import 'package:supermarket_pos/ui/activation.dart';
import 'package:supermarket_pos/ui/sale_screen.dart';

import 'screens_test.dart' show loadFonts;

List<int> _str(List<String> s) => [
  for (final x in s) ...[...x.codeUnits, 0],
  0,
  if (s.isEmpty) 0,
];

/// A system (type 1) with a UUID and a board (type 2) with a serial.
List<int> smbios({List<int>? uuid, String serial = 'MB123456'}) => [
  1, 0x1B, 0, 0, 1, 2, 0, 0, //
  ...(uuid ?? List.generate(16, (i) => i * 7 + 1)),
  6, 0, 0,
  ..._str(['Acme', 'Box']),
  2, 8, 1, 0, 1, 2, 0, 3,
  ..._str(['Asus', 'B450', serial]),
  127, 4, 2, 0, 0, 0,
];

/// Stands in for the licence server: signs like the Laravel admin does.
class FakeServer implements LicenceClient {
  FakeServer() : keys = ed.generateKey();
  final ed.KeyPair keys;
  String status = 'pending';
  bool online = true;
  final asked = <Map<String, Object?>>[];

  String get publicKey => base64.encode(keys.publicKey.bytes);

  String sign(Map<String, Object?> payload, [ed.PrivateKey? key]) {
    final body = utf8.encode(jsonEncode(payload));
    final sig = ed.sign(key ?? keys.privateKey, Uint8List.fromList(body));
    String b64(List<int> b) => base64Url.encode(b).replaceAll('=', '');
    return '${b64(body)}.${b64(sig)}';
  }

  @override
  Future<LicenceReply> ask(Map<String, Object?> request) async {
    asked.add(request);
    if (!online) throw Exception('no internet');
    return (
      status: status,
      licence: status == 'active' ? sign({'p': request['product'], 'm': request['machine'], 'i': 1, 't': 0}) : null,
    );
  }
}

void main() {
  final a = machineCode(['board:Asus/B450/MB123456', 'uuid:0108']);
  final b = machineCode(['board:Asus/B450/MB999999', 'uuid:0108']);

  test('machine codes have a fixed, readable shape', () {
    expect(a, matches(RegExp(r'^[0-9A-Z]{4}(-[0-9A-Z]{4}){3}$')));
    expect(a, isNot(contains(RegExp('[ILOU]'))));
    expect(a, isNot(b));
  });

  test('a licence fits only the app and machine the server signed it for', () {
    final server = FakeServer();
    final good = server.sign({'p': licenseProduct, 'm': a});
    expect(licenceFits(server.publicKey, good, licenseProduct, a), isTrue);
    expect(licenceFits(server.publicKey, good, licenseProduct, b), isFalse, reason: 'copied to another computer');
    expect(licenceFits(server.publicKey, good, 'other-app', a), isFalse);
    expect(licenceFits(FakeServer().publicKey, good, licenseProduct, a), isFalse, reason: 'another key');
    final forged = server.sign({'p': licenseProduct, 'm': a}, ed.generateKey().privateKey);
    expect(licenceFits(server.publicKey, forged, licenseProduct, a), isFalse, reason: 'not signed by the server');
    final payload = base64Url.encode(utf8.encode('{"p":"$licenseProduct","m":"$b"}')).replaceAll('=', '');
    expect(licenceFits(server.publicKey, '$payload.${good.split('.')[1]}', licenseProduct, b), isFalse);
    expect(licenceFits(server.publicKey, 'garbage', licenseProduct, a), isFalse);
    expect(licenceFits('', good, licenseProduct, a), isFalse);
  });

  test('a licence signed by the Laravel admin (PHP sodium) is accepted', () {
    const key = 'Pzm8yRkdGg8Wv/xo+QUpLWltywIMlfGc4dEFBJzXYOg=';
    const licence =
        'eyJwIjoic3VwZXJtYXJrZXQtcG9zIiwibSI6Iks3TTItOVFYQS00VFBSLUgzWkQiLCJpIjoxLCJ0IjoxNzk2NzQ1NjAwfQ'
        '.f5MiUxfhDMcnyC9m5j5-Xn1rx8FjqbC49COvR-mltiMEsYswL2NcST5Koh7ACE3I7CL32auexET99TLoOayYDQ';
    expect(licenceFits(key, licence, 'supermarket-pos', 'K7M2-9QXA-4TPR-H3ZD'), isTrue);
    expect(licenceFits(key, licence, 'supermarket-pos', 'K7M2-9QXA-4TPR-H3ZE'), isFalse);
  });

  test('the motherboard serial and system UUID are read from SMBIOS', () {
    final parts = readSmbios(smbios());
    final uuid = List.generate(16, (i) => (i * 7 + 1).toRadixString(16).padLeft(2, '0')).join();
    expect(parts, ['board:Asus/B450/MB123456', 'uuid:$uuid']);
  });

  test('placeholder serials and UUIDs are ignored', () {
    expect(readSmbios(smbios(serial: 'To be filled by O.E.M.', uuid: List.filled(16, 0))), isEmpty);
    expect(readSmbios(smbios(serial: 'Default string', uuid: List.filled(16, 0xFF))), isEmpty);
    expect(readSmbios(smbios(serial: '00000000')).single, startsWith('uuid:'));
  });

  test('broken tables do not crash', () {
    expect(readSmbios([]), isEmpty);
    expect(readSmbios([1, 2, 0]), isEmpty);
    expect(readSmbios(smbios().sublist(0, 20)), isEmpty);
  });

  group('activation', () {
    late Pos pos;
    late FakeServer server;
    var now = DateTime(2026, 12, 10);
    setUp(() {
      now = DateTime(2026, 12, 10);
      pos = Pos(Db.memory(), clock: () => now);
      server = FakeServer();
    });
    tearDown(() => pos.db.close());

    Activation make({String machine = 'K7M2-9QXA-4TPR-H3ZD'}) => Activation(
      pos,
      machine: machine,
      client: server,
      publicKey: server.publicKey,
      version: '1.0.9',
      computer: 'CAISSE-1',
    );

    test('a new till asks the server and waits for approval', () async {
      pos.set('shopName', 'Nour');
      final act = make();
      expect(act.active, isFalse);
      await act.check();
      expect(act.status, 'pending');
      expect(act.active, isFalse);
      expect(server.asked.single, containsPair('machine', 'K7M2-9QXA-4TPR-H3ZD'));
      expect(server.asked.single, containsPair('shop', 'Nour'));
      expect(server.asked.single, containsPair('has_sales', false));

      server.status = 'active';
      await act.check();
      expect(act.active, isTrue);
      expect(pos.db.setting('license'), isNotEmpty);
      act.dispose();
    });

    test('once approved, it works offline for good', () async {
      server.status = 'active';
      final first = make();
      await first.check();
      first.dispose();
      server.online = false;
      final next = make();
      expect(next.active, isTrue, reason: 'licence kept in the database');
      await next.check();
      expect(next.status, 'offline');
      expect(next.active, isTrue);
      next.dispose();
    });

    test('a blocked till loses its licence the next time it is online', () async {
      server.status = 'active';
      final act = make();
      await act.check();
      server.status = 'blocked';
      await act.check();
      expect(act.active, isFalse);
      expect(pos.db.setting('license'), isNull);
      act.dispose();
    });

    test('the data copied to another computer does not open it', () async {
      server.status = 'active';
      final here = make();
      await here.check();
      here.dispose();
      server.status = 'pending';
      final copy = make(machine: 'AAAA-BBBB-CCCC-DDDD');
      expect(copy.active, isFalse);
      await copy.check();
      expect(copy.active, isFalse);
      copy.dispose();
    });

    test('a till that already sold keeps selling offline until the grace date', () async {
      server.online = false;
      final act = make();
      await act.check();
      expect(act.active, isFalse, reason: 'no sales: a fresh install');

      pos.add(CartLine.of(pos.products.first, 1));
      pos.pay();
      await act.check();
      expect(act.active, isTrue);
      expect(server.asked.last, containsPair('has_sales', true));

      now = DateTime(2027, 3, 1);
      expect(act.active, isFalse, reason: 'grace is over');
      act.dispose();
    });
  });

  group('activation screen', () {
    setUpAll(loadFonts);
    late Pos pos;
    late FakeServer server;
    setUp(() {
      pos = Pos(Db.memory());
      server = FakeServer();
    });
    tearDown(() => pos.db.close());

    testWidgets('the till stays locked until the owner approves it', (tester) async {
      tester.view.physicalSize = const Size(1366, 768);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final act = Activation(pos, machine: a, client: server, publicKey: server.publicKey);
      await tester.runAsync(act.check);
      await tester.pumpWidget(PosApp(pos, activation: act));
      await tester.pumpAndSettle();
      expect(find.byType(ActivationScreen), findsOneWidget);
      expect(find.text(a), findsOneWidget);
      expect(find.byKey(const ValueKey('status pending')), findsOneWidget);

      server.online = false;
      await tester.runAsync(act.check);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('status offline')), findsOneWidget);

      server
        ..online = true
        ..status = 'active';
      await tester.runAsync(act.check);
      await tester.pumpAndSettle();
      expect(find.byType(SaleScreen), findsOneWidget);
      act.dispose();
    });
  });
}
