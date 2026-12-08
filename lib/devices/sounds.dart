import 'dart:ffi';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;

/// Silent base class; tests and unsupported systems use it as is.
class Sounds {
  bool enabled = true;

  void scanned() => play('scan');
  void error() => play('error');
  void sold() => play('sold');

  void play(String name) {}
}

/// Notes of each sound as (frequency in Hz, milliseconds); 0 Hz is a pause.
const _tunes = {
  'scan': [(1760, 90)],
  'error': [(330, 150), (0, 60), (262, 260)],
  'sold': [(784, 90), (988, 90), (1319, 90), (1568, 220)],
};

/// A small WAV file made here, so the app ships and downloads no audio.
Uint8List wav(List<(int, int)> notes) {
  const rate = 22050;
  final samples = <int>[];
  for (final (hz, ms) in notes) {
    final n = rate * ms ~/ 1000;
    for (var i = 0; i < n; i++) {
      // Short fades keep the notes from clicking.
      final fade = min(1.0, min(i, n - i) / (rate * .008));
      samples.add((sin(2 * pi * hz * i / rate) * fade * 22000).round());
    }
  }
  final data = ByteData(44 + samples.length * 2);
  void tag(int at, String s) {
    for (var i = 0; i < 4; i++) {
      data.setUint8(at + i, s.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little);
  data.setUint16(22, 1, Endian.little);
  data.setUint32(24, rate, Endian.little);
  data.setUint32(28, rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (final (i, s) in samples.indexed) {
    data.setInt16(44 + i * 2, s, Endian.little);
  }
  return data.buffer.asUint8List();
}

class SystemSounds extends Sounds {
  SystemSounds._(this._files);

  static Future<SystemSounds> create(String folder) async {
    final dir = await Directory(p.join(folder, 'sounds')).create(recursive: true);
    final files = <String, String>{};
    for (final e in _tunes.entries) {
      final file = File(p.join(dir.path, '${e.key}.wav'));
      await file.writeAsBytes(wav(e.value));
      files[e.key] = file.path;
    }
    return SystemSounds._(files);
  }

  final Map<String, String> _files;

  late final int Function(Pointer<Utf16>, int, int) _playSound = DynamicLibrary.open('winmm.dll')
      .lookupFunction<Int32 Function(Pointer<Utf16>, IntPtr, Uint32), int Function(Pointer<Utf16>, int, int)>(
        'PlaySoundW',
      );

  @override
  void play(String name) {
    if (!enabled) return;
    final file = _files[name]!;
    if (Platform.isWindows) {
      const async = 0x1, noDefault = 0x2, fromFile = 0x20000;
      using((arena) => _playSound(file.toNativeUtf16(allocator: arena), 0, async | noDefault | fromFile));
    } else if (Platform.isMacOS) {
      Process.run('afplay', [file]).ignore();
    }
  }
}
