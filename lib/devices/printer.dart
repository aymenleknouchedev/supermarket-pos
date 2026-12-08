import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import '../core/i18n.dart';

class PrinterException implements Exception {
  const PrinterException(this.message);
  final String message;

  @override
  String toString() => message;
}

abstract class Printer {
  factory Printer.system() => Platform.isWindows ? WindowsPrinter() : NoPrinter();

  /// Names of the printers installed on this computer.
  List<String> list();

  /// Sends raw ESC/POS bytes, untouched by the printer driver.
  Future<void> send(String name, Uint8List data);
}

class NoPrinter implements Printer {
  @override
  List<String> list() => const [];

  @override
  Future<void> send(String name, Uint8List data) async =>
      throw PrinterException(tr('الطباعة متاحة على ويندوز فقط', 'L’impression n’est possible que sous Windows'));
}

final class _PrinterInfo4 extends Struct {
  external Pointer<Utf16> name;
  external Pointer<Utf16> server;
  @Uint32()
  external int attributes;
}

final class _DocInfo1 extends Struct {
  external Pointer<Utf16> docName;
  external Pointer<Utf16> outputFile;
  external Pointer<Utf16> dataType;
}

/// Talks to the Windows print spooler (winspool.drv).
class WindowsPrinter implements Printer {
  static const _localAndShared = 0x02 | 0x04;

  @override
  List<String> list() {
    final spool = DynamicLibrary.open('winspool.drv');
    final enumPrinters = spool
        .lookupFunction<
          Int32 Function(Uint32, Pointer<Utf16>, Uint32, Pointer<Uint8>, Uint32, Pointer<Uint32>, Pointer<Uint32>),
          int Function(int, Pointer<Utf16>, int, Pointer<Uint8>, int, Pointer<Uint32>, Pointer<Uint32>)
        >('EnumPrintersW');
    return using((arena) {
      final needed = arena<Uint32>();
      final count = arena<Uint32>();
      enumPrinters(_localAndShared, nullptr, 4, nullptr, 0, needed, count);
      if (needed.value == 0) return <String>[];
      final buffer = arena<Uint8>(needed.value);
      if (enumPrinters(_localAndShared, nullptr, 4, buffer, needed.value, needed, count) == 0) return <String>[];
      final info = buffer.cast<_PrinterInfo4>();
      return [for (var i = 0; i < count.value; i++) info[i].name.toDartString()];
    });
  }

  @override
  Future<void> send(String name, Uint8List data) => Isolate.run(() => _write(name, data));

  static void _write(String name, Uint8List data) {
    final spool = DynamicLibrary.open('winspool.drv');
    final open = spool
        .lookupFunction<
          Int32 Function(Pointer<Utf16>, Pointer<IntPtr>, Pointer<Void>),
          int Function(Pointer<Utf16>, Pointer<IntPtr>, Pointer<Void>)
        >('OpenPrinterW');
    final startDoc = spool
        .lookupFunction<
          Uint32 Function(IntPtr, Uint32, Pointer<_DocInfo1>),
          int Function(int, int, Pointer<_DocInfo1>)
        >('StartDocPrinterW');
    final startPage = spool.lookupFunction<Int32 Function(IntPtr), int Function(int)>('StartPagePrinter');
    final write = spool
        .lookupFunction<
          Int32 Function(IntPtr, Pointer<Uint8>, Uint32, Pointer<Uint32>),
          int Function(int, Pointer<Uint8>, int, Pointer<Uint32>)
        >('WritePrinter');
    final endPage = spool.lookupFunction<Int32 Function(IntPtr), int Function(int)>('EndPagePrinter');
    final endDoc = spool.lookupFunction<Int32 Function(IntPtr), int Function(int)>('EndDocPrinter');
    final close = spool.lookupFunction<Int32 Function(IntPtr), int Function(int)>('ClosePrinter');

    using((arena) {
      final handle = arena<IntPtr>();
      if (open(name.toNativeUtf16(allocator: arena), handle, nullptr) == 0) {
        throw PrinterException(tr('تعذّر فتح الطابعة $name', 'Impossible d’ouvrir l’imprimante $name'));
      }
      final h = handle.value;
      try {
        final doc = arena<_DocInfo1>();
        doc.ref
          ..docName = 'POS'.toNativeUtf16(allocator: arena)
          ..outputFile = nullptr
          ..dataType = 'RAW'.toNativeUtf16(allocator: arena);
        if (startDoc(h, 1, doc) == 0) {
          throw PrinterException(tr('الطابعة رفضت المهمة', 'L’imprimante a refusé la tâche'));
        }
        try {
          startPage(h);
          final bytes = arena<Uint8>(data.length);
          bytes.asTypedList(data.length).setAll(0, data);
          final written = arena<Uint32>();
          if (write(h, bytes, data.length, written) == 0 || written.value != data.length) {
            throw PrinterException(
              tr(
                'لم تُرسل البيانات كاملة إلى الطابعة',
                'Les données n’ont pas été envoyées entièrement à l’imprimante',
              ),
            );
          }
          endPage(h);
        } finally {
          endDoc(h);
        }
      } finally {
        close(h);
      }
    });
  }
}
