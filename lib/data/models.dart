import 'package:flutter/painting.dart';

class Category {
  const Category(this.id, this.name, this.color, this.tint);
  final String id;
  final String name;
  final Color color;
  final Color tint;
}

const pinnedTab = Category('pin', 'المثبّتة', Color(0xFFF4B223), Color(0xFFFFE9BD));

const categories = [
  Category('bread', 'المخبزة', Color(0xFFD98E32), Color(0xFFFFE9BD)),
  Category('veg', 'الخضر', Color(0xFF4E9A3B), Color(0xFFD7F0C6)),
  Category('dairy', 'الألبان', Color(0xFF3D8BD4), Color(0xFFD4E9FB)),
  Category('drink', 'المشروبات', Color(0xFFE5432F), Color(0xFFFFDCD5)),
  Category('grocery', 'البقالة', Color(0xFF8B5CC7), Color(0xFFEADFFA)),
];

Category categoryOf(String id) => categories.firstWhere((c) => c.id == id, orElse: () => categories.last);

class Product {
  const Product({
    this.id,
    required this.name,
    this.barcode,
    required this.price,
    this.category = 'grocery',
    this.art = 'box',
    this.byWeight = false,
    this.pinned = false,
    this.pinOrder = 0,
    this.demo = false,
  });

  final int? id;
  final String name;
  final String? barcode;

  /// Whole dinars, per piece or per kilogram when [byWeight].
  final int price;
  final String category;
  final String art;
  final bool byWeight;
  final bool pinned;
  final int pinOrder;

  /// One of the example products created on first run.
  final bool demo;
}

class CartLine {
  CartLine({
    this.productId,
    required this.name,
    required this.price,
    required this.qty,
    this.byWeight = false,
    this.art = 'box',
    this.category = 'grocery',
  });

  factory CartLine.of(Product p, double qty) => CartLine(
    productId: p.id,
    name: p.name,
    price: p.price,
    qty: qty,
    byWeight: p.byWeight,
    art: p.art,
    category: p.category,
  );

  factory CartLine.fromJson(Map<String, dynamic> j) => CartLine(
    productId: j['productId'] as int?,
    name: j['name'] as String,
    price: j['price'] as int,
    qty: (j['qty'] as num).toDouble(),
    byWeight: j['byWeight'] as bool,
    art: j['art'] as String,
    category: j['category'] as String,
  );

  final int? productId;
  final String name;
  final int price;
  double qty;
  final bool byWeight;
  final String art;
  final String category;

  int get total => (price * qty).round();

  Map<String, dynamic> toJson() => {
    'productId': productId,
    'name': name,
    'price': price,
    'qty': qty,
    'byWeight': byWeight,
    'art': art,
    'category': category,
  };
}

class Sale {
  const Sale({required this.id, required this.total, required this.at, this.voided = false});
  final int id;
  final int total;
  final DateTime at;
  final bool voided;
  int get number => 1000 + id;
}

class HeldCart {
  const HeldCart(this.id, this.at, this.lines);
  final int id;
  final DateTime at;
  final List<CartLine> lines;
  int get total => lines.fold(0, (s, l) => s + l.total);
}
