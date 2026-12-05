import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supermarket_pos/data/db.dart';
import 'package:supermarket_pos/data/models.dart';
import 'package:supermarket_pos/state/pos.dart';
import 'package:supermarket_pos/update/update_gate.dart';
import 'package:supermarket_pos/update/updater.dart';

void main() {
  late Directory tmp;
  late HttpServer server;
  late List<int> installer;
  late Map<String, Object> manifest;
  final launched = <File>[];
  late String base;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('pos-update');
    installer = utf8.encode('pretend installer');
    manifest = {'build': 5, 'sha256': sha256.convert(installer).toString()};
    launched.clear();
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    base = 'http://127.0.0.1:${server.port}';
    server.listen((r) {
      if (r.uri.path.endsWith('version.json')) {
        r.response.write(jsonEncode(manifest));
      } else if (r.uri.path == '/download/build-5/$installerName') {
        r.response.add(installer);
      } else {
        r.response.statusCode = 404;
      }
      r.response.close();
    });
  });

  tearDown(() async {
    await server.close(force: true);
    await tmp.delete(recursive: true);
  });

  Updater updater({int current = 4}) => Updater(
    dir: Directory('${tmp.path}/updates'),
    current: current,
    base: base,
    launch: (f) async => launched.add(f),
  );

  test('downloads a newer build and keeps requiring it offline', () async {
    final u = updater();
    expect(await u.check(), CheckResult.ready);
    expect(u.mustUpdate, isTrue);
    await server.close(force: true);
    final later = updater();
    await later.restore();
    expect(later.ready, 5);
    expect(await later.check(), CheckResult.ready);
  });

  test('being offline with nothing downloaded requires nothing', () async {
    final u = updater();
    await server.close(force: true);
    expect(await u.check(), CheckResult.offline);
    expect(u.mustUpdate, isFalse);
  });

  test('a damaged download is never required', () async {
    manifest['sha256'] = 'abc';
    final u = updater();
    expect(await u.check(), CheckResult.offline);
    expect(u.mustUpdate, isFalse);
  });

  test('the same build is not an update, and a done update is cleaned up', () async {
    expect(await updater(current: 5).check(), CheckResult.upToDate);
    await updater().check();
    final updated = updater(current: 5);
    await updated.restore();
    expect(updated.ready, isNull);
    expect(Directory('${tmp.path}/updates').existsSync(), isFalse);
  });

  test('two failed installs allow selling until the next start', () async {
    final u = updater();
    await u.check();
    await u.install();
    expect(u.canSkip, isFalse);
    final again = updater();
    await again.restore();
    await again.install();
    expect(launched.length, 2);
    expect(again.canSkip, isTrue);
    again.skip();
    expect(again.mustUpdate, isFalse);
  });

  test('never covers an open bill or a total still being paid', () async {
    var now = DateTime(2026, 12, 5, 10);
    final pos = Pos(Db.memory(), clock: () => now);
    final u = updater();
    await u.check();
    expect(updateBlocks(pos, u), isTrue);
    pos.add(CartLine.of(pos.products.first, 1));
    expect(updateBlocks(pos, u), isFalse);
    pos.pay();
    expect(updateBlocks(pos, u), isFalse);
    now = now.add(changeTime);
    expect(updateBlocks(pos, u), isTrue);
    pos.db.close();
  });
}
