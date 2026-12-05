import 'package:flutter/foundation.dart';

import '../data/db.dart';
import '../data/models.dart';

class Pos extends ChangeNotifier {
  Pos(this.db, {DateTime Function()? clock}) : now = clock ?? DateTime.now {
    products = db.products();
    cart = db.loadCart();
    selected = cart.length - 1;
    held = db.held();
  }

  final Db db;
  final DateTime Function() now;

  late List<Product> products;
  late List<CartLine> cart;
  late List<HeldCart> held;
  int selected = -1;

  /// The sale just paid; its total stays on screen until the next item.
  Sale? paid;
  List<CartLine> _paidLines = [];

  int get total => cart.fold(0, (s, l) => s + l.total);

  CartLine? get current => selected >= 0 && selected < cart.length ? cart[selected] : null;

  List<Product> get pinned => [
    for (final p in products)
      if (p.pinned) p,
  ];

  Product? byBarcode(String code) {
    for (final p in products) {
      if (p.barcode == code) return p;
    }
    return null;
  }

  void _changed() {
    db.saveCart(cart);
    notifyListeners();
  }

  void add(CartLine line) {
    paid = null;
    final i = line.productId == null
        ? -1
        : cart.indexWhere((l) => l.productId == line.productId && l.price == line.price);
    if (i < 0) {
      cart.add(line);
      selected = cart.length - 1;
    } else {
      cart[i].qty += line.qty;
      selected = i;
    }
    _changed();
  }

  void select(int i) {
    selected = i;
    notifyListeners();
  }

  void setQty(double qty) {
    final line = current;
    if (line == null) return;
    if (qty <= 0) return removeSelected();
    line.qty = qty;
    _changed();
  }

  void removeSelected() {
    if (current == null) return;
    cart.removeAt(selected);
    selected = cart.length - 1;
    _changed();
  }

  void clear() {
    cart.clear();
    selected = -1;
    _changed();
  }

  void hold() {
    if (cart.isEmpty) return;
    db.hold(cart, now());
    held = db.held();
    clear();
  }

  /// Brings a held bill back; an open one is held in its place.
  void resume(HeldCart h) {
    if (cart.isNotEmpty) db.hold(cart, now());
    db.dropHeld(h.id);
    held = db.held();
    paid = null;
    cart = h.lines;
    selected = cart.length - 1;
    _changed();
  }

  /// One touch: the cashier works out the change themselves.
  void pay() {
    if (cart.isEmpty) return;
    paid = db.addSale(cart, now());
    _paidLines = cart;
    cart = [];
    selected = -1;
    notifyListeners();
  }

  void undoPay() {
    final sale = paid;
    if (sale == null || cart.isNotEmpty) return;
    db.voidSale(sale.id);
    cart = _paidLines;
    selected = cart.length - 1;
    paid = null;
    _changed();
  }

  void voidSale(int id) {
    db.voidSale(id);
    if (paid?.id == id) paid = null;
    notifyListeners();
  }

  void reload() {
    products = db.products();
    notifyListeners();
  }

  /// Returns false when another product already uses the barcode.
  bool saveProduct(Product p) {
    if (p.barcode != null && products.any((o) => o.barcode == p.barcode && o.id != p.id)) {
      return false;
    }
    db.saveProduct(p);
    reload();
    return true;
  }

  void deleteProduct(int id) {
    db.deleteProduct(id);
    reload();
  }

  void deleteDemoProducts() {
    db.deleteDemoProducts();
    reload();
  }

  void movePin(Product p, int delta) {
    final ids = [for (final x in pinned) x.id!];
    final i = ids.indexOf(p.id!);
    final j = i + delta;
    if (i < 0 || j < 0 || j >= ids.length) return;
    ids.insert(j, ids.removeAt(i));
    db.setPinOrder(ids);
    reload();
  }

  int get nextPinOrder => pinned.fold(0, (m, p) => p.pinOrder >= m ? p.pinOrder + 1 : m);
}
