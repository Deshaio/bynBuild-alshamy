import 'package:flutter/material.dart';

import 'store.dart';

const red = Color(0xFFD32027);
const darkRed = Color(0xFF9E1219);
const blush = Color(0xFFFFF0F0);

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

class Empty extends StatelessWidget {
  const Empty(this.icon, this.text, {super.key});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(radius: 44, backgroundColor: blush, child: Icon(icon, size: 42, color: red)),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16)),
          ]),
        ),
      );
}

class QtyButton extends StatelessWidget {
  const QtyButton(this.product, {super.key});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final q = store.cart[product.id] ?? 0;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
      child: !product.available
          ? const Text('غير متوفر', key: ValueKey('na'), style: TextStyle(color: Colors.grey))
          : q == 0
              ? SizedBox(
                  key: const ValueKey('add'),
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => store.setQty(product.id, 1),
                    icon: const Icon(Icons.add_shopping_cart, size: 18),
                    label: const Text('أضف'),
                  ),
                )
              : FittedBox(
                  key: const ValueKey('step'),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton.filledTonal(
                        onPressed: () => store.setQty(product.id, q - 1), icon: const Icon(Icons.remove)),
                    SizedBox(
                      width: 36,
                      child: Text('$q',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    ),
                    IconButton.filled(
                        onPressed: () => store.setQty(product.id, q + 1), icon: const Icon(Icons.add)),
                  ]),
                ),
    );
  }
}

class ProductCard extends StatelessWidget {
  const ProductCard(this.product, {super.key});
  final Product product;

  @override
  Widget build(BuildContext context) {
    final p = product;
    final fallback = Center(child: Text(p.emoji, style: const TextStyle(fontSize: 56)));
    final favorite = store.favorites.contains(p.id);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 14 * (1 - v)), child: c)),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                DecoratedBox(
                  decoration: BoxDecoration(color: blush, borderRadius: BorderRadius.circular(14)),
                  child: p.image.isEmpty
                      ? fallback
                      : ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(p.image, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
                        ),
                ),
                if (p.offer)
                  const PositionedDirectional(
                    top: 6,
                    start: 6,
                    child: Badge(label: Text('عرض'), backgroundColor: darkRed),
                  ),
                PositionedDirectional(
                  top: 0,
                  end: 0,
                  child: IconButton(
                    onPressed: () => store.toggleFavorite(p.id),
                    icon: Icon(favorite ? Icons.favorite : Icons.favorite_border, color: red),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 6),
            Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(p.unit, maxLines: 1, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            FittedBox(
              child: Row(children: [
                Text(money(p.price), style: const TextStyle(color: red, fontSize: 17, fontWeight: FontWeight.bold)),
                if (p.offer) ...[
                  const SizedBox(width: 6),
                  Text(money(p.oldPrice!),
                      style: const TextStyle(color: Colors.grey, decoration: TextDecoration.lineThrough)),
                ],
              ]),
            ),
            const SizedBox(height: 6),
            SizedBox(height: 44, child: Center(child: QtyButton(p))),
          ]),
        ),
      ),
    );
  }
}
