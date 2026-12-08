import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/i18n.dart';
import '../core/license.dart';
import 'pos.dart';

/// What the licence server said.
typedef LicenceReply = ({String status, String? licence});

/// Talks to the licence server. Replaced in tests.
abstract class LicenceClient {
  Future<LicenceReply> ask(Map<String, Object?> request);
}

class HttpLicenceClient implements LicenceClient {
  HttpLicenceClient(this.server);
  final String server;

  @override
  Future<LicenceReply> ask(Map<String, Object?> request) async {
    final http = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await http.postUrl(Uri.parse('$server/api/v1/activate'));
      req.headers
        ..contentType = ContentType.json
        ..set(HttpHeaders.acceptHeader, 'application/json');
      req.write(jsonEncode(request));
      final res = await req.close().timeout(const Duration(seconds: 15));
      final body = jsonDecode(await res.transform(utf8.decoder).join());
      return (status: '${body['status']}', licence: body['licence'] as String?);
    } finally {
      http.close(force: true);
    }
  }
}

/// Whether this computer may sell. The licence is kept in the database, so a
/// copy of the data on another computer no longer fits and asks again.
class Activation extends ChangeNotifier {
  Activation(
    this.pos, {
    required this.machine,
    required this.client,
    this.publicKey = licensePublicKey,
    this.product = licenseProduct,
    this.version = '',
    this.computer = '',
    DateTime? graceUntil,
  }) : graceUntil = graceUntil ?? DateTime(2027, 2, 1);

  final Pos pos;
  final LicenceClient client;
  final String publicKey;
  final String product;
  final String version;
  final String computer;

  /// What the till shows and the owner may read out over the phone.
  final String machine;

  /// Tills that sold before online activation keep working while the server
  /// cannot be reached, until this date, so an update never stops a shop.
  final DateTime graceUntil;

  /// checking, pending, active, blocked, offline or error.
  String status = 'checking';
  Timer? _timer;

  String get _licence => pos.db.setting('license') ?? '';
  bool get licensed => licenceFits(publicKey, _licence, product, machine);
  bool get _hasSales => pos.db.recentSales(1).isNotEmpty;

  bool get active => licensed || (status == 'offline' && _hasSales && pos.now().isBefore(graceUntil));

  /// Asks now, then again: often while waiting, rarely once active.
  void start() {
    unawaited(check());
  }

  Future<void> check() async {
    _timer?.cancel();
    try {
      final reply = await client.ask({
        'product': product,
        'machine': machine,
        'version': version,
        'computer': computer,
        'shop': pos.text('shopName'),
        'phone': pos.text('shopPhone'),
        'has_sales': _hasSales,
      });
      status = reply.status;
      if (status == 'active' && reply.licence != null && licenceFits(publicKey, reply.licence!, product, machine)) {
        if (reply.licence != _licence) {
          final first = !licensed;
          pos.db.setSetting('license', reply.licence);
          if (first) pos.log('app', tr('تفعيل البرنامج على هذا الجهاز', 'Programme activé sur cet ordinateur'));
        }
      } else if (status == 'active') {
        status = 'error';
      } else if (status == 'blocked' && _licence.isNotEmpty) {
        pos.db.setSetting('license', null);
        pos.log('app', tr('أوقف صاحب البرنامج هذا الجهاز', 'Ordinateur bloqué par l’éditeur'));
      }
    } catch (_) {
      status = 'offline';
    }
    if (status == 'pending' || status == 'offline' || status == 'error') {
      _timer = Timer(Duration(seconds: active ? 600 : 10), check);
    } else {
      _timer = Timer(const Duration(hours: 6), check);
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
