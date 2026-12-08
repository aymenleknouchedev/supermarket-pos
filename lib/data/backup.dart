import 'dart:io';

import 'package:path/path.dart' as p;

import 'db.dart';

/// A spreadsheet file Excel opens with Arabic intact.
String csvText(List<List<Object?>> rows) {
  String cell(Object? v) => '"${(v ?? '').toString().replaceAll('"', '""')}"';
  return '\u{FEFF}${rows.map((r) => r.map(cell).join(',')).join('\r\n')}\r\n';
}

/// One folder per day holding a full copy of the data (`pos.db`) and
/// spreadsheets: `products.csv`, and that day's `sales.csv` and `audit.csv`.
class Backups {
  Backups(this.db, this.folder, {this.keep = 30});

  final Db db;
  final Directory folder;

  /// How many days are kept.
  final int keep;

  static final _dayName = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  List<Directory> _days() {
    if (!folder.existsSync()) return [];
    return [
      for (final d in folder.listSync().whereType<Directory>())
        if (_dayName.hasMatch(p.basename(d.path))) d,
    ]..sort((a, b) => a.path.compareTo(b.path));
  }

  bool doneFor(DateTime day) => File(p.join(folder.path, dayKey(day), 'pos.db')).existsSync();

  /// Writes today's copy, replacing it if there is one.
  void write(DateTime now) {
    final earlier = _days().where((d) => p.basename(d.path).compareTo(dayKey(now)) < 0).toList();
    final today = Directory(p.join(folder.path, dayKey(now)))..createSync(recursive: true);
    // Copy aside first, so a failure never destroys a good copy.
    final copy = p.join(today.path, 'pos.db.new');
    db.backup(copy);
    File(copy).renameSync(p.join(today.path, 'pos.db'));
    File(p.join(today.path, 'products.csv')).writeAsStringSync(csvText(db.productRows()));
    _writeSales(today, now);
    // Sales made after the previous copy belong to that day's sheet.
    if (earlier.isNotEmpty) _writeSales(earlier.last, DateTime.parse(p.basename(earlier.last.path)));
    final all = _days();
    for (final old in all.take(all.length > keep ? all.length - keep : 0)) {
      old.deleteSync(recursive: true);
    }
  }

  void _writeSales(Directory dir, DateTime day) {
    final from = DateTime(day.year, day.month, day.day);
    final rows = db.saleRows(from, DateTime(day.year, day.month, day.day + 1));
    File(p.join(dir.path, 'sales.csv')).writeAsStringSync(csvText(rows));
    File(p.join(dir.path, 'audit.csv')).writeAsStringSync(csvText(db.auditRows(day)));
  }
}
