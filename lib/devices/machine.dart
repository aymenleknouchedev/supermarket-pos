import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

/// Reads what identifies the motherboard from the firmware's SMBIOS tables:
/// the board's serial number and the system UUID. Both stay the same when
/// Windows is reinstalled or a disk is changed, and differ on another computer.
List<String> machineParts() {
  final table = _smbios();
  final parts = <String>[];
  if (table != null) parts.addAll(readSmbios(table));
  // Boards with neither a serial nor a UUID: fall back to the Windows install.
  if (parts.length < 2) {
    final guid = _windowsGuid();
    if (guid != null) parts.add('win:$guid');
  }
  return parts;
}

/// Parses raw SMBIOS structures. Separate from Windows so tests can feed it.
List<String> readSmbios(List<int> t) {
  String? board, boardMaker, boardModel, uuid;
  var i = 0;
  while (i + 4 <= t.length) {
    final type = t[i], len = t[i + 1];
    if (len < 4 || i + len > t.length) break;
    // Strings follow the formatted part, each ending in 0, the set ending in 00.
    final strings = <String>[];
    var j = i + len;
    final current = <int>[];
    while (j < t.length) {
      if (t[j] == 0) {
        if (current.isEmpty) break;
        strings.add(String.fromCharCodes(current).trim());
        current.clear();
      } else {
        current.add(t[j]);
      }
      j++;
    }
    final next = (strings.isEmpty ? i + len + 1 : j) + 1;
    String? str(int at) {
      if (at >= len) return null;
      final n = t[i + at];
      return n == 0 || n > strings.length ? null : strings[n - 1];
    }

    if (type == 1 && len >= 0x19) {
      final bytes = t.sublist(i + 8, i + 24);
      final hex = [for (final b in bytes) b.toRadixString(16).padLeft(2, '0')].join();
      if (_realUuid(bytes)) uuid = hex;
    } else if (type == 2 && board == null) {
      boardMaker = str(4);
      boardModel = str(5);
      final serial = str(7);
      if (serial != null && _realSerial(serial)) board = serial;
    } else if (type == 127) {
      break;
    }
    i = next;
  }
  return [if (board != null) 'board:${boardMaker ?? ''}/${boardModel ?? ''}/$board', if (uuid != null) 'uuid:$uuid'];
}

bool _realUuid(List<int> b) {
  if (b.every((x) => x == 0) || b.every((x) => x == 0xFF)) return false;
  // A placeholder some makers leave in: 03000200-0400-0500-0006-000700080009.
  const placeholder = [3, 0, 2, 0, 4, 0, 5, 0, 0, 6, 0, 7, 0, 8, 0, 9];
  for (var i = 0; i < 16; i++) {
    if (b[i] != placeholder[i]) return true;
  }
  return false;
}

bool _realSerial(String s) {
  final v = s.toLowerCase().replaceAll(RegExp(r'[\s.\-_]'), '');
  if (v.length < 4) return false;
  if (RegExp(r'^(.)\1*$').hasMatch(v)) return false;
  const junk = [
    'defaultstring',
    'tobefilledbyoem',
    'none',
    'notspecified',
    'notapplicable',
    'systemserialnumber',
    'baseboardserialnumber',
    'serialnumber',
    'oem',
    'na',
    'unknown',
  ];
  return !junk.contains(v) && !v.startsWith('tobefilled');
}

/// GetSystemFirmwareTable('RSMB'): a header of 8 bytes, then the structures.
List<int>? _smbios() {
  if (!Platform.isWindows) return null;
  try {
    final get = DynamicLibrary.open('kernel32.dll')
        .lookupFunction<
          Uint32 Function(Uint32, Uint32, Pointer<Uint8>, Uint32),
          int Function(int, int, Pointer<Uint8>, int)
        >('GetSystemFirmwareTable');
    const rsmb = 0x52534D42;
    final size = get(rsmb, 0, nullptr, 0);
    if (size <= 8) return null;
    final buf = calloc<Uint8>(size);
    try {
      final got = get(rsmb, 0, buf, size);
      if (got <= 8 || got > size) return null;
      final all = buf.asTypedList(got);
      final length = all[4] | all[5] << 8 | all[6] << 16 | all[7] << 24;
      return List<int>.of(all.sublist(8, (8 + length).clamp(8, got)));
    } finally {
      calloc.free(buf);
    }
  } catch (_) {
    return null;
  }
}

String? _windowsGuid() {
  if (!Platform.isWindows) return null;
  try {
    final r = Process.runSync('reg', ['query', r'HKLM\SOFTWARE\Microsoft\Cryptography', '/v', 'MachineGuid']);
    final m = RegExp(r'MachineGuid\s+REG_SZ\s+(\S+)').firstMatch('${r.stdout}');
    return m?.group(1)?.toLowerCase();
  } catch (_) {
    return null;
  }
}
