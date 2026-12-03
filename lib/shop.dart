import 'package:flutter/material.dart';

import 'store.dart';
import 'widgets.dart';

class ShopPage extends StatefulWidget {
  const ShopPage({super.key});
  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  static const all = 'الكل', offers = 'العروض', favs = 'المفضلة';
  String category = all;
  String query = '';
  late final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  String normal(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[أإآ]'), 'ا')
      .replaceAll('ة', 'ه')
      .replaceAll('ى', 'ي')
      .trim();

  @override
  Widget build(BuildContext context) {
    final categories = [all, offers, favs, ...{for (final p in store.products) p.category}];
    final selected = categories.contains(category) ? category : all;
    final shown = store.products.where((p) {
      final inCategory = switch (selected) {
        all => true,
        offers => p.offer,
        favs => store.favorites.contains(p.id),
        _ => p.category == selected,
      };
      return inCategory && normal(p.name).contains(normal(query));
    }).toList();

    return RefreshIndicator(
      onRefresh: store.refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Column(children: [
                if (store.demo)
                  const Card(
                    color: Color(0xFFFFF4D6),
                    child: ListTile(
                        leading: Icon(Icons.info_outline), title: Text('الأصناف والأسعار الحالية تجريبية')),
                  ),
                if (store.offline)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('تعذر تحديث الأسعار، المعروض آخر نسخة محفوظة', style: TextStyle(color: darkRed)),
                  ),
                TextField(
                  controller: search,
                  onChanged: (v) => setState(() => query = v),
                  decoration: InputDecoration(
                    hintText: 'بتدور على إيه؟',
                    prefixIcon: const Icon(Icons.search, color: red),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() {
                              search.clear();
                              query = '';
                            }),
                          ),
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 48,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final c in categories)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          label: Text(c),
                          selected: c == selected,
                          showCheckmark: false,
                          selectedColor: red,
                          labelStyle: TextStyle(color: c == selected ? Colors.white : darkRed),
                          onSelected: (_) => setState(() => category = c),
                        ),
                      ),
                  ]),
                ),
              ]),
            ),
          ),
          if (shown.isEmpty)
            const SliverFillRemaining(hasScrollBody: false, child: Empty(Icons.search_off, 'مفيش منتجات هنا'))
          else
            SliverPadding(
              padding: const EdgeInsets.all(8),
              sliver: SliverGrid(
                gridDelegate:
                    const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisExtent: 280),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => ProductCard(shown[i], key: ValueKey(shown[i].id)),
                  childCount: shown.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
