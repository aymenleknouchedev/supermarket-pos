import 'package:flutter/material.dart';

import '../core/art.dart';
import '../core/theme.dart';
import 'widgets.dart';
import '../core/i18n.dart';

/// The drawings a home screen product can wear. Returns the chosen key.
Future<String?> pickIcon(BuildContext context, String current) => showModal<String>(
  context,
  width: 1180,
  height: 720,
  child: Builder(
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ModalHeader(tr('اختر أيقونة المنتج', 'Choisir l’icône du produit')),
        const SizedBox(height: 12),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 10,
              mainAxisExtent: 108,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: productArt.length,
            itemBuilder: (context, i) {
              final key = productArt.keys.elementAt(i);
              return Tap(
                key: Key('icon $key'),
                onTap: () => Navigator.pop(context, key),
                child: Container(
                  decoration: BoxDecoration(
                    color: tintOf(key),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: current == key ? C.ink : Colors.transparent, width: 3),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ProductArt(key, size: 60),
                      const SizedBox(height: 4),
                      Text(artNames[key] ?? '', maxLines: 1, style: ts(15)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  ),
);

/// Shows the chosen drawing; touching it reopens the gallery.
class IconChoice extends StatelessWidget {
  const IconChoice(this.art, {super.key, required this.onTap});
  final String art;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    child: Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(color: tintOf(art), borderRadius: BorderRadius.circular(16)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          ProductArt(art, size: 44),
          const SizedBox(width: 8),
          Flexible(child: Text(tr('الأيقونة', 'Icône'), maxLines: 1, style: ts(16))),
        ],
      ),
    ),
  );
}
