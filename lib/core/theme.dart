import 'package:flutter/material.dart';

/// "زيتون وزعفران" — the palette approved from design/v2.html.
abstract final class C {
  static const bg = Color(0xFFEFECE3);
  static const card = Color(0xFFFFFDF8);
  static const ink = Color(0xFF1C241D);
  static const muted = Color(0xFF737A6F);
  static const line = Color(0xFFE0DBCD);
  static const dock = Color(0xFF173A2C);
  static const dockInk = Color(0xFFCFE0D3);
  static const brand = Color(0xFF1F6B47);
  static const accent = Color(0xFFF4B223);
  static const accentInk = Color(0xFF2A1D00);
  static const accentShade = Color(0xFF9F7417);
  static const tag = Color(0xFFFFD84D);
  static const paper = Color(0xFFFFFEF9);
  static const paperLine = Color(0xFFECEBE2);
  static const selected = Color(0xFFFFF6D6);
  static const red = Color(0xFFC43D2F);
}

TextStyle ts(double size, {FontWeight w = FontWeight.w700, Color? color, double height = 1.35}) => TextStyle(
  fontFamily: 'Cairo',
  fontSize: size,
  fontWeight: w,
  color: color,
  height: height,
  fontFeatures: const [FontFeature.tabularFigures()],
);

/// 12500 -> "12,500"
String money(num v) {
  final s = v.round().abs().toString();
  final b = StringBuffer(v < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

String kilos(double v) => v.toStringAsFixed(3);

const _tints = {
  'chicken': 0xFFFFE9BD,
  'meat': 0xFFFFDCD5,
  'fish': 0xFFD4E9FB,
  'carrot': 0xFFD7F0C6,
  'pepper': 0xFFFFDCD5,
  'garlic': 0xFFD7F0C6,
  'apple': 0xFFD7F0C6,
  'lemon': 0xFFD7F0C6,
  'watermelon': 0xFFD7F0C6,
  'grapes': 0xFFD7F0C6,
  'strawberry': 0xFFFFDCD5,
  'dates': 0xFFFFE9BD,
  'yogurt': 0xFFD4E9FB,
  'butter': 0xFFD4E9FB,
  'juice': 0xFFFFDCD5,
  'pasta': 0xFFFFE9BD,
  'rice': 0xFFFFE9BD,
  'biscuit': 0xFFFFE9BD,
  'bread': 0xFFFFE9BD,
  'croissant': 0xFFFFE9BD,
  'flat': 0xFFFFE9BD,
  'semoule': 0xFFFFE9BD,
  'egg': 0xFFD4E9FB,
  'milk': 0xFFD4E9FB,
  'cheese': 0xFFD4E9FB,
  'water': 0xFFD4E9FB,
  'potato': 0xFFD7F0C6,
  'tomato': 0xFFD7F0C6,
  'onion': 0xFFD7F0C6,
  'banana': 0xFFD7F0C6,
  'orange': 0xFFD7F0C6,
  'olive': 0xFFD7F0C6,
  'soda': 0xFFFFDCD5,
};

/// Background behind a product drawing.
Color tintOf(String art) => Color(_tints[art] ?? 0xFFEADFFA);
