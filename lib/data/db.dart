import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

import 'models.dart';

class Db {
  Db(this._db) {
    _migrate();
  }

  factory Db.open(String path) => Db(sqlite3.open(path));
  factory Db.memory() => Db(sqlite3.openInMemory());

  final Database _db;

  void _migrate() {
    _db.execute('PRAGMA journal_mode = WAL');
    // A sale must survive a power cut.
    _db.execute('PRAGMA synchronous = FULL');
    if (_db.userVersion >= 1) return;
    _transaction(() {
      _db.execute('''
        CREATE TABLE products(
          id INTEGER PRIMARY KEY, name TEXT NOT NULL, barcode TEXT UNIQUE,
          price INTEGER NOT NULL, category TEXT NOT NULL, art TEXT NOT NULL,
          by_weight INTEGER NOT NULL DEFAULT 0, pinned INTEGER NOT NULL DEFAULT 0,
          pin_order INTEGER NOT NULL DEFAULT 0, demo INTEGER NOT NULL DEFAULT 0,
          deleted INTEGER NOT NULL DEFAULT 0);
        CREATE TABLE sales(
          id INTEGER PRIMARY KEY AUTOINCREMENT, total INTEGER NOT NULL,
          at INTEGER NOT NULL, voided INTEGER NOT NULL DEFAULT 0);
        CREATE TABLE sale_items(
          sale_id INTEGER NOT NULL REFERENCES sales(id), product_id INTEGER,
          name TEXT NOT NULL, price INTEGER NOT NULL, qty REAL NOT NULL, total INTEGER NOT NULL);
        CREATE TABLE held(id INTEGER PRIMARY KEY AUTOINCREMENT, at INTEGER NOT NULL, lines TEXT NOT NULL);
        CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT NOT NULL);
      ''');
      _seed();
      _db.userVersion = 1;
    });
  }

  T _transaction<T>(T Function() body) {
    _db.execute('BEGIN IMMEDIATE');
    try {
      final r = body();
      _db.execute('COMMIT');
      return r;
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  void _seed() {
    const rows = [
      ('خبز', 15, 'bread', 'bread', false),
      ('كرواسون', 40, 'bread', 'croissant', false),
      ('مطلوع', 50, 'bread', 'flat', false),
      ('بيض', 22, 'dairy', 'egg', false),
      ('حليب كيس', 25, 'dairy', 'milk', false),
      ('جبن أحمر', 1400, 'dairy', 'cheese', true),
      ('زيتون', 480, 'grocery', 'olive', true),
      ('بطاطا', 85, 'veg', 'potato', true),
      ('طماطم', 120, 'veg', 'tomato', true),
      ('بصل', 70, 'veg', 'onion', true),
      ('موز', 390, 'veg', 'banana', true),
      ('برتقال', 180, 'veg', 'orange', true),
      ('ماء 1.5 ل', 40, 'drink', 'water', false),
      ('مشروب غازي', 130, 'drink', 'soda', false),
      ('قهوة 250 غ', 270, 'grocery', 'coffee', false),
    ];
    var order = 0;
    for (final (name, price, cat, art, weight) in rows) {
      saveProduct(
        Product(
          name: name,
          price: price,
          category: cat,
          art: art,
          byWeight: weight,
          pinned: true,
          pinOrder: order++,
          demo: true,
        ),
      );
    }
  }

  Product _product(Row r) => Product(
    id: r['id'] as int,
    name: r['name'] as String,
    barcode: r['barcode'] as String?,
    price: r['price'] as int,
    category: r['category'] as String,
    art: r['art'] as String,
    byWeight: r['by_weight'] == 1,
    pinned: r['pinned'] == 1,
    pinOrder: r['pin_order'] as int,
    demo: r['demo'] == 1,
  );

  List<Product> products() =>
      _db.select('SELECT * FROM products WHERE deleted = 0 ORDER BY pin_order, name').map(_product).toList();

  /// Inserts or updates. Throws [SqliteException] on a duplicate barcode.
  int saveProduct(Product p) {
    final values = [
      p.name, p.barcode, p.price, p.category, p.art,
      p.byWeight ? 1 : 0, p.pinned ? 1 : 0, p.pinOrder, p.demo ? 1 : 0, //
    ];
    if (p.id == null) {
      _db.execute(
        'INSERT INTO products(name,barcode,price,category,art,by_weight,pinned,pin_order,demo) VALUES(?,?,?,?,?,?,?,?,?)',
        values,
      );
      return _db.lastInsertRowId;
    }
    _db.execute(
      'UPDATE products SET name=?,barcode=?,price=?,category=?,art=?,by_weight=?,pinned=?,pin_order=?,demo=? WHERE id=?',
      [...values, p.id],
    );
    return p.id!;
  }

  void deleteProduct(int id) =>
      _db.execute('UPDATE products SET deleted = 1, pinned = 0, barcode = NULL WHERE id = ?', [id]);

  void deleteDemoProducts() =>
      _db.execute('UPDATE products SET deleted = 1, pinned = 0, barcode = NULL WHERE demo = 1');

  void setPinOrder(List<int> ids) => _transaction(() {
    for (var i = 0; i < ids.length; i++) {
      _db.execute('UPDATE products SET pin_order = ? WHERE id = ?', [i, ids[i]]);
    }
  });

  Sale addSale(List<CartLine> lines, DateTime at) => _transaction(() {
    final total = lines.fold(0, (s, l) => s + l.total);
    _db.execute('INSERT INTO sales(total, at) VALUES(?, ?)', [total, at.millisecondsSinceEpoch]);
    final id = _db.lastInsertRowId;
    for (final l in lines) {
      _db.execute('INSERT INTO sale_items VALUES(?,?,?,?,?,?)', [id, l.productId, l.name, l.price, l.qty, l.total]);
    }
    _db.execute("DELETE FROM kv WHERE k = 'cart'");
    return Sale(id: id, total: total, at: at);
  });

  void voidSale(int id) => _db.execute('UPDATE sales SET voided = 1 WHERE id = ?', [id]);

  List<Sale> recentSales([int limit = 40]) => _db
      .select('SELECT * FROM sales ORDER BY id DESC LIMIT ?', [limit])
      .map(
        (r) => Sale(
          id: r['id'] as int,
          total: r['total'] as int,
          at: DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
          voided: r['voided'] == 1,
        ),
      )
      .toList();

  (int count, int total) salesSince(DateTime from) {
    final r = _db.select('SELECT COUNT(*) c, COALESCE(SUM(total), 0) t FROM sales WHERE voided = 0 AND at >= ?', [
      from.millisecondsSinceEpoch,
    ]).first;
    return (r['c'] as int, r['t'] as int);
  }

  static String _encode(List<CartLine> lines) => jsonEncode([for (final l in lines) l.toJson()]);

  static List<CartLine> _decode(String s) => [
    for (final j in jsonDecode(s) as List) CartLine.fromJson(j as Map<String, dynamic>),
  ];

  void saveCart(List<CartLine> lines) => _db.execute("INSERT OR REPLACE INTO kv VALUES('cart', ?)", [_encode(lines)]);

  List<CartLine> loadCart() {
    final r = _db.select("SELECT v FROM kv WHERE k = 'cart'");
    return r.isEmpty ? [] : _decode(r.first['v'] as String);
  }

  void hold(List<CartLine> lines, DateTime at) =>
      _db.execute('INSERT INTO held(at, lines) VALUES(?, ?)', [at.millisecondsSinceEpoch, _encode(lines)]);

  List<HeldCart> held() => _db
      .select('SELECT * FROM held ORDER BY id')
      .map(
        (r) => HeldCart(
          r['id'] as int,
          DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
          _decode(r['lines'] as String),
        ),
      )
      .toList();

  void dropHeld(int id) => _db.execute('DELETE FROM held WHERE id = ?', [id]);

  /// A consistent copy of the whole database, taken before an update.
  void backup(String path) {
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
    _db.execute('VACUUM INTO ?', [path]);
  }

  void close() => _db.dispose();
}
