import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:sqlite3/sqlite3.dart';

import 'models.dart';
import '../core/i18n.dart';

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

class Db {
  Db(this._db) {
    _db.execute('PRAGMA journal_mode = WAL');
    // A sale must survive a power cut.
    _db.execute('PRAGMA synchronous = FULL');
    if (_db.userVersion < 1) _transaction(_createV1);
    if (_db.userVersion < 2) _transaction(_upgradeToV2);
    if (_db.userVersion < 3) _transaction(_upgradeToV3);
  }

  factory Db.open(String path) => Db(sqlite3.open(path));
  factory Db.memory() => Db(sqlite3.openInMemory());

  final Database _db;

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

  /// The schema of release 1.0.1; later versions only add to it.
  void _createV1() {
    for (final sql in schemaV1) {
      _db.execute(sql);
    }
    const rows = [
      ('خبز', 15, 'bread', false),
      ('كرواسون', 40, 'croissant', false),
      ('مطلوع', 50, 'flat', false),
      ('بيض', 22, 'egg', false),
      ('حليب كيس', 25, 'milk', false),
      ('جبن أحمر', 1400, 'cheese', true),
      ('زيتون', 480, 'olive', true),
      ('بطاطا', 85, 'potato', true),
      ('طماطم', 120, 'tomato', true),
      ('بصل', 70, 'onion', true),
      ('موز', 390, 'banana', true),
      ('برتقال', 180, 'orange', true),
      ('ماء 1.5 ل', 40, 'water', false),
      ('مشروب غازي', 130, 'soda', false),
      ('قهوة 250 غ', 270, 'coffee', false),
    ];
    for (final (i, (name, price, art, weight)) in rows.indexed) {
      _db.execute(
        "INSERT INTO products(name,price,category,art,by_weight,pinned,pin_order,demo) VALUES(?,?,'grocery',?,?,1,?,1)",
        [name, price, art, weight ? 1 : 0, i],
      );
    }
    _db.userVersion = 1;
  }

  static const schemaV1 = [
    '''CREATE TABLE products(
      id INTEGER PRIMARY KEY, name TEXT NOT NULL, barcode TEXT UNIQUE,
      price INTEGER NOT NULL, category TEXT NOT NULL, art TEXT NOT NULL,
      by_weight INTEGER NOT NULL DEFAULT 0, pinned INTEGER NOT NULL DEFAULT 0,
      pin_order INTEGER NOT NULL DEFAULT 0, demo INTEGER NOT NULL DEFAULT 0,
      deleted INTEGER NOT NULL DEFAULT 0)''',
    '''CREATE TABLE sales(
      id INTEGER PRIMARY KEY AUTOINCREMENT, total INTEGER NOT NULL,
      at INTEGER NOT NULL, voided INTEGER NOT NULL DEFAULT 0)''',
    '''CREATE TABLE sale_items(
      sale_id INTEGER NOT NULL REFERENCES sales(id), product_id INTEGER,
      name TEXT NOT NULL, price INTEGER NOT NULL, qty REAL NOT NULL, total INTEGER NOT NULL)''',
    'CREATE TABLE held(id INTEGER PRIMARY KEY AUTOINCREMENT, at INTEGER NOT NULL, lines TEXT NOT NULL)',
    'CREATE TABLE kv(k TEXT PRIMARY KEY, v TEXT NOT NULL)',
  ];

  void _upgradeToV2() {
    _db.execute('CREATE TABLE suppliers(id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL)');
    _db.execute('CREATE TABLE cash(day TEXT PRIMARY KEY, amount INTEGER NOT NULL)');
    _db.execute('CREATE TABLE counts(id INTEGER PRIMARY KEY, at INTEGER NOT NULL, items TEXT NOT NULL)');
    _db.execute('ALTER TABLE products ADD COLUMN cost INTEGER');
    _db.execute('ALTER TABLE products ADD COLUMN stock REAL');
    _db.execute('ALTER TABLE products ADD COLUMN supplier_id INTEGER');
    _db.execute('ALTER TABLE sale_items ADD COLUMN cost INTEGER');
    _db.execute('ALTER TABLE sale_items ADD COLUMN by_weight INTEGER NOT NULL DEFAULT 0');
    // The open bill and the held ones become the open customers.
    final bills = <Map<String, dynamic>>[];
    final cart = setting('cart');
    final old = [?cart, for (final r in _db.select('SELECT lines FROM held ORDER BY id')) r['lines'] as String];
    for (final text in old) {
      final lines = jsonDecode(text) as List;
      if (lines.isNotEmpty) bills.add({'n': bills.length + 1, 'lines': lines});
    }
    if (bills.isNotEmpty) setSetting('bills', jsonEncode({'active': 0, 'bills': bills}));
    _db.execute('DELETE FROM held');
    setSetting('cart', null);
    _db.userVersion = 2;
  }

  void _upgradeToV3() {
    _db.execute('ALTER TABLE products ADD COLUMN expiry INTEGER');
    _db.execute('ALTER TABLE sales ADD COLUMN customer_id INTEGER');
    _db.execute(
      'CREATE TABLE customers(id INTEGER PRIMARY KEY, name TEXT NOT NULL, phone TEXT NOT NULL, '
      'deleted INTEGER NOT NULL DEFAULT 0)',
    );
    _db.execute(
      'CREATE TABLE moves(id INTEGER PRIMARY KEY, at INTEGER NOT NULL, kind TEXT NOT NULL, amount INTEGER NOT NULL, '
      'note TEXT NOT NULL, customer_id INTEGER, deleted INTEGER NOT NULL DEFAULT 0)',
    );
    _db.execute(
      'CREATE TABLE audit(id INTEGER PRIMARY KEY, at INTEGER NOT NULL, kind TEXT NOT NULL, text TEXT NOT NULL, '
      'amount INTEGER)',
    );
    _db.execute('CREATE INDEX audit_at ON audit(at)');
    _db.execute('CREATE INDEX moves_at ON moves(at)');
    _db.userVersion = 3;
  }

  // Settings.

  String? setting(String key) {
    final r = _db.select('SELECT v FROM kv WHERE k = ?', [key]);
    return r.isEmpty ? null : r.first['v'] as String;
  }

  void setSetting(String key, String? value) => value == null
      ? _db.execute('DELETE FROM kv WHERE k = ?', [key])
      : _db.execute('INSERT OR REPLACE INTO kv VALUES(?, ?)', [key, value]);

  // Open bills.

  void saveBills(List<Bill> bills, int active) => setSetting(
    'bills',
    jsonEncode({
      'active': active,
      'bills': [for (final b in bills) b.toJson()],
    }),
  );

  (List<Bill>, int) loadBills() {
    final text = setting('bills');
    if (text == null) return ([Bill(1)], 0);
    final j = jsonDecode(text) as Map<String, dynamic>;
    final bills = [for (final b in j['bills'] as List) Bill.fromJson(b as Map<String, dynamic>)];
    if (bills.isEmpty) return ([Bill(1)], 0);
    return (bills, min(max(j['active'] as int, 0), bills.length - 1));
  }

  // Products and suppliers.

  Product _product(Row r) => Product(
    id: r['id'] as int,
    name: r['name'] as String,
    barcode: r['barcode'] as String?,
    price: r['price'] as int,
    cost: r['cost'] as int?,
    stock: (r['stock'] as num?)?.toDouble(),
    art: r['art'] as String,
    byWeight: r['by_weight'] == 1,
    pinned: r['pinned'] == 1,
    pinOrder: r['pin_order'] as int,
    demo: r['demo'] == 1,
    supplierId: r['supplier_id'] as int?,
    expiry: r['expiry'] == null ? null : DateTime.fromMillisecondsSinceEpoch(r['expiry'] as int),
  );

  List<Product> products() =>
      _db.select('SELECT * FROM products WHERE deleted = 0 ORDER BY pin_order, name').map(_product).toList();

  /// Inserts or updates. Throws [SqliteException] on a duplicate barcode.
  int saveProduct(Product p) {
    final values = [
      p.name, p.barcode, p.price, p.cost, p.stock, p.art, p.byWeight ? 1 : 0, //
      p.pinned ? 1 : 0, p.pinOrder, p.demo ? 1 : 0, p.supplierId, p.expiry?.millisecondsSinceEpoch,
    ];
    if (p.id == null) {
      _db.execute(
        'INSERT INTO products(name,barcode,price,cost,stock,art,by_weight,pinned,pin_order,demo,supplier_id,expiry,category) '
        "VALUES(?,?,?,?,?,?,?,?,?,?,?,?,'grocery')",
        values,
      );
      return _db.lastInsertRowId;
    }
    _db.execute(
      'UPDATE products SET name=?,barcode=?,price=?,cost=?,stock=?,art=?,by_weight=?,pinned=?,pin_order=?,'
      'demo=?,supplier_id=?,expiry=? WHERE id=?',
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

  List<Supplier> suppliers() => _db
      .select('SELECT * FROM suppliers ORDER BY name')
      .map((r) => Supplier(id: r['id'] as int, name: r['name'] as String, phone: r['phone'] as String))
      .toList();

  int saveSupplier(Supplier s) {
    if (s.id == null) {
      _db.execute('INSERT INTO suppliers(name, phone) VALUES(?, ?)', [s.name, s.phone]);
      return _db.lastInsertRowId;
    }
    _db.execute('UPDATE suppliers SET name = ?, phone = ? WHERE id = ?', [s.name, s.phone, s.id]);
    return s.id!;
  }

  void deleteSupplier(int id) => _transaction(() {
    _db.execute('UPDATE products SET supplier_id = NULL WHERE supplier_id = ?', [id]);
    _db.execute('DELETE FROM suppliers WHERE id = ?', [id]);
  });

  // Sales.

  /// Records the sale and takes the quantities out of stock.
  Sale addSale(List<CartLine> lines, DateTime at, {int? customerId}) => _transaction(() {
    final total = sumOf(lines);
    _db.execute('INSERT INTO sales(total, at, customer_id) VALUES(?, ?, ?)', [
      total,
      at.millisecondsSinceEpoch,
      customerId,
    ]);
    final id = _db.lastInsertRowId;
    for (final l in lines) {
      _db.execute(
        'INSERT INTO sale_items(sale_id,product_id,name,price,qty,total,by_weight,cost) '
        'VALUES(?,?,?,?,?,?,?,(SELECT cost FROM products WHERE id = ?))',
        [id, l.productId, l.name, l.price, l.qty, l.total, l.byWeight ? 1 : 0, l.productId],
      );
      _db.execute('UPDATE products SET stock = stock - ? WHERE id = ? AND stock IS NOT NULL', [l.qty, l.productId]);
    }
    return Sale(id: id, total: total, at: at, customerId: customerId);
  });

  /// Cancels a sale once, putting its quantities back.
  void voidSale(int id) => _transaction(() {
    _db.execute('UPDATE sales SET voided = 1 WHERE id = ? AND voided = 0', [id]);
    if (_db.updatedRows == 0) return;
    for (final r in _db.select('SELECT product_id, qty FROM sale_items WHERE sale_id = ?', [id])) {
      _db.execute('UPDATE products SET stock = stock + ? WHERE id = ? AND stock IS NOT NULL', [
        r['qty'],
        r['product_id'],
      ]);
    }
  });

  Sale _sale(Row r) => Sale(
    id: r['id'] as int,
    total: r['total'] as int,
    at: DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
    voided: r['voided'] == 1,
    customerId: r['customer_id'] as int?,
  );

  List<Sale> recentSales([int limit = 60]) =>
      _db.select('SELECT * FROM sales ORDER BY id DESC LIMIT ?', [limit]).map(_sale).toList();

  List<CartLine> saleLines(int id) => _db
      .select('SELECT * FROM sale_items WHERE sale_id = ?', [id])
      .map(
        (r) => CartLine(
          productId: r['product_id'] as int?,
          name: r['name'] as String,
          price: r['price'] as int,
          qty: (r['qty'] as num).toDouble(),
          byWeight: r['by_weight'] == 1,
        ),
      )
      .toList();

  // Money.

  int morningCash(DateTime day) {
    final r = _db.select('SELECT amount FROM cash WHERE day = ?', [dayKey(day)]);
    return r.isEmpty ? 0 : r.first['amount'] as int;
  }

  void setMorningCash(DateTime day, int amount) =>
      _db.execute('INSERT OR REPLACE INTO cash VALUES(?, ?)', [dayKey(day), amount]);

  /// The last [count] calendar days, [today] first.
  List<DayTotals> days(DateTime today, [int count = 30]) {
    final list = [for (var i = 0; i < count; i++) DayTotals(DateTime(today.year, today.month, today.day - i))];
    final byKey = {for (final d in list) dayKey(d.day): d..morning = morningCash(d.day)};
    final from = list.last.day.millisecondsSinceEpoch;
    for (final r in _db.select('SELECT at, total, customer_id FROM sales WHERE voided = 0 AND at >= ?', [from])) {
      final d = byKey[dayKey(DateTime.fromMillisecondsSinceEpoch(r['at'] as int))];
      if (d == null) continue;
      d.count++;
      d.sales += r['total'] as int;
      if (r['customer_id'] != null) d.credit += r['total'] as int;
    }
    for (final r in _db.select('SELECT at, kind, amount FROM moves WHERE deleted = 0 AND at >= ?', [from])) {
      final d = byKey[dayKey(DateTime.fromMillisecondsSinceEpoch(r['at'] as int))];
      if (d == null) continue;
      final amount = r['amount'] as int;
      switch (r['kind']) {
        case 'debt':
          d.debtPaid += amount;
        case 'expense':
          d.expenses += amount;
        case 'supplier':
          d.suppliers += amount;
        default:
          d.withdrawals += amount;
      }
    }
    for (final r in _db.select(
      'SELECT s.at, i.total, i.qty, i.cost FROM sale_items i JOIN sales s ON s.id = i.sale_id '
      'WHERE s.voided = 0 AND s.at >= ?',
      [from],
    )) {
      final d = byKey[dayKey(DateTime.fromMillisecondsSinceEpoch(r['at'] as int))];
      if (d == null) continue;
      final total = r['total'] as int;
      final cost = r['cost'] as int?;
      if (cost == null) {
        d.uncosted += total;
      } else {
        d.profit += total - (cost * (r['qty'] as num)).round();
      }
    }
    return list;
  }

  // Credit customers.

  List<Customer> customers() => [
    for (final r in _db.select(
      'SELECT c.*, '
      '(SELECT COALESCE(SUM(total), 0) FROM sales WHERE customer_id = c.id AND voided = 0) - '
      "(SELECT COALESCE(SUM(amount), 0) FROM moves WHERE customer_id = c.id AND kind = 'debt' AND deleted = 0) "
      'AS balance FROM customers c WHERE c.deleted = 0 ORDER BY balance DESC, c.name',
    ))
      Customer(
        id: r['id'] as int,
        name: r['name'] as String,
        phone: r['phone'] as String,
        balance: r['balance'] as int,
      ),
  ];

  int saveCustomer(Customer c) {
    if (c.id == null) {
      _db.execute('INSERT INTO customers(name, phone) VALUES(?, ?)', [c.name, c.phone]);
      return _db.lastInsertRowId;
    }
    _db.execute('UPDATE customers SET name = ?, phone = ? WHERE id = ?', [c.name, c.phone, c.id]);
    return c.id!;
  }

  void deleteCustomer(int id) => _db.execute('UPDATE customers SET deleted = 1 WHERE id = ?', [id]);

  /// Credit sales (positive) and payments (negative), oldest first.
  List<({DateTime at, int amount, int? sale})> customerHistory(int id) {
    final rows = [
      for (final r in _db.select('SELECT id, at, total FROM sales WHERE customer_id = ? AND voided = 0', [id]))
        (at: DateTime.fromMillisecondsSinceEpoch(r['at'] as int), amount: r['total'] as int, sale: r['id'] as int?),
      for (final r in _db.select(
        "SELECT at, amount FROM moves WHERE customer_id = ? AND kind = 'debt' AND deleted = 0",
        [id],
      ))
        (at: DateTime.fromMillisecondsSinceEpoch(r['at'] as int), amount: -(r['amount'] as int), sale: null),
    ];
    return rows..sort((a, b) => a.at.compareTo(b.at));
  }

  // Money in and out of the drawer.

  int addMove(CashMove m) {
    _db.execute('INSERT INTO moves(at, kind, amount, note, customer_id) VALUES(?, ?, ?, ?, ?)', [
      m.at.millisecondsSinceEpoch,
      m.kind,
      m.amount,
      m.note,
      m.customerId,
    ]);
    return _db.lastInsertRowId;
  }

  void deleteMove(int id) => _db.execute('UPDATE moves SET deleted = 1 WHERE id = ?', [id]);

  List<CashMove> moves(DateTime day) {
    final from = DateTime(day.year, day.month, day.day);
    final to = DateTime(day.year, day.month, day.day + 1);
    return [
      for (final r in _db.select('SELECT * FROM moves WHERE deleted = 0 AND at >= ? AND at < ? ORDER BY id DESC', [
        from.millisecondsSinceEpoch,
        to.millisecondsSinceEpoch,
      ]))
        CashMove(
          id: r['id'] as int,
          at: DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
          kind: r['kind'] as String,
          amount: r['amount'] as int,
          note: r['note'] as String,
          customerId: r['customer_id'] as int?,
        ),
    ];
  }

  // The owner's log.

  void addAudit(DateTime at, String kind, String text, [int? amount]) => _db.execute(
    'INSERT INTO audit(at, kind, text, amount) VALUES(?, ?, ?, ?)',
    [at.millisecondsSinceEpoch, kind, text, amount],
  );

  /// One day's log, latest first.
  List<AuditEntry> audit(DateTime day) {
    final from = DateTime(day.year, day.month, day.day);
    final to = DateTime(day.year, day.month, day.day + 1);
    return [
      for (final r in _db.select('SELECT * FROM audit WHERE at >= ? AND at < ? ORDER BY id DESC', [
        from.millisecondsSinceEpoch,
        to.millisecondsSinceEpoch,
      ]))
        AuditEntry(
          at: DateTime.fromMillisecondsSinceEpoch(r['at'] as int),
          kind: r['kind'] as String,
          text: r['text'] as String,
          amount: r['amount'] as int?,
        ),
    ];
  }

  // Spreadsheets for the daily backup; the first row is the header.

  List<List<Object?>> productRows() => [
    [
      tr('المنتج', 'Produit'),
      tr('الباركود', 'Code-barres'),
      tr('الكمية', 'Quantité'),
      tr('سعر الشراء', 'Prix d’achat'),
      tr('سعر البيع', 'Prix de vente'),
      tr('بالوزن', 'Au poids'),
      tr('المورّد', 'Fournisseur'),
      tr('الهاتف', 'Téléphone'),
      tr('الصلاحية', 'Péremption'),
    ],
    for (final r in _db.select(
      'SELECT p.*, s.name AS supplier, s.phone FROM products p LEFT JOIN suppliers s ON s.id = p.supplier_id '
      'WHERE p.deleted = 0 ORDER BY p.name',
    ))
      [
        r['name'], r['barcode'], r['stock'], r['cost'], r['price'], //
        r['by_weight'] == 1 ? tr('نعم', 'Oui') : tr('لا', 'Non'), r['supplier'], r['phone'],
        r['expiry'] == null ? '' : dayKey(DateTime.fromMillisecondsSinceEpoch(r['expiry'] as int)),
      ],
  ];

  List<List<Object?>> saleRows(DateTime from, DateTime to) => [
    [
      tr('الفاتورة', 'Ticket'),
      tr('الوقت', 'Heure'),
      tr('المنتج', 'Produit'),
      tr('الكمية', 'Quantité'),
      tr('السعر', 'Prix'),
      tr('المجموع', 'Total'),
      tr('سعر الشراء', 'Prix d’achat'),
      tr('ملغاة', 'Annulé'),
      tr('بالدين', 'À crédit'),
    ],
    for (final r in _db.select(
      'SELECT s.id, s.at, s.voided, i.name, i.qty, i.price, i.total, i.cost, c.name AS customer FROM sales s '
      'JOIN sale_items i ON i.sale_id = s.id LEFT JOIN customers c ON c.id = s.customer_id '
      'WHERE s.at >= ? AND s.at < ? ORDER BY s.id',
      [from.millisecondsSinceEpoch, to.millisecondsSinceEpoch],
    ))
      [
        Sale(id: r['id'] as int, total: 0, at: from).number,
        DateTime.fromMillisecondsSinceEpoch(r['at'] as int).toString().substring(0, 19),
        r['name'], r['qty'], r['price'], r['total'], r['cost'], //
        r['voided'] == 1 ? tr('نعم', 'Oui') : '',
        r['customer'],
      ],
  ];

  List<List<Object?>> auditRows(DateTime day) => [
    [tr('الوقت', 'Heure'), tr('النوع', 'Type'), tr('ما حدث', 'Événement'), tr('المبلغ', 'Montant')],
    for (final e in audit(day).reversed)
      [e.at.toString().substring(11, 19), auditKinds[e.kind] ?? e.kind, e.text, e.amount],
  ];

  // Stock counts.

  /// Saves a finished count and corrects the stock by the difference found, so
  /// sales made after a product was checked stay deducted.
  void applyCount(List<CountItem> items, DateTime at) => _transaction(() {
    _db.execute('INSERT INTO counts(at, items) VALUES(?, ?)', [
      at.millisecondsSinceEpoch,
      jsonEncode([for (final i in items) i.toJson()]),
    ]);
    for (final i in items) {
      _db.execute('UPDATE products SET stock = CASE WHEN stock IS NULL THEN ? ELSE stock + ? END WHERE id = ?', [
        i.actual,
        i.difference,
        i.productId,
      ]);
    }
    setSetting('count', null);
  });

  List<StockCount> counts([int limit = 30]) => _db
      .select('SELECT * FROM counts ORDER BY id DESC LIMIT ?', [limit])
      .map((r) => StockCount(DateTime.fromMillisecondsSinceEpoch(r['at'] as int), decodeCount(r['items'] as String)))
      .toList();

  static List<CountItem> decodeCount(String text) => [
    for (final j in jsonDecode(text) as List) CountItem.fromJson(j as Map<String, dynamic>),
  ];

  /// A consistent copy of the whole database, taken before an update.
  void backup(String path) {
    final file = File(path);
    if (file.existsSync()) file.deleteSync();
    _db.execute('VACUUM INTO ?', [path]);
  }

  void close() => _db.dispose();
}
