import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

const catalogUrl = String.fromEnvironment('CATALOG_URL');

class Product {
  Product.fromJson(Map<String, dynamic> j)
      : id = '${j['id']}',
        name = j['name'] as String,
        unit = (j['unit'] ?? '') as String,
        price = (j['price'] as num).toDouble(),
        oldPrice = (j['old_price'] as num?)?.toDouble(),
        category = (j['category'] ?? 'أخرى') as String,
        emoji = (j['emoji'] ?? '🛒') as String,
        image = (j['image'] ?? '') as String,
        available = (j['available'] ?? true) as bool;

  final String id, name, unit, category, emoji, image;
  final double price;
  final double? oldPrice;
  final bool available;
  bool get offer => oldPrice != null && oldPrice! > price;
}

String money(num v) => '${v == v.roundToDouble() ? v.round() : v.toStringAsFixed(2)} ج';

String latinDigits(String s) {
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i').replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
  }
  return s;
}

/// Normalises a number for wa.me (Egyptian local numbers get the country code).
String waNumber(String raw) {
  var n = latinDigits(raw).replaceAll(RegExp(r'\D'), '');
  if (n.startsWith('00')) n = n.substring(2);
  if (n.startsWith('01') && n.length == 11) n = '2$n';
  return n;
}

Future<bool> openLink(String url) async {
  try {
    return await const MethodChannel('shamy/open').invokeMethod<bool>('open', url) ?? false;
  } catch (_) {
    return false;
  }
}

final store = Store();

class Store extends ChangeNotifier {
  late SharedPreferences _prefs;
  List<Product> products = [];
  Map<String, dynamic> info = {};
  bool demo = false;
  bool offline = false;
  final cart = <String, int>{};
  final favorites = <String>{};
  final orders = <Map<String, dynamic>>[];

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    try {
      _apply(await rootBundle.loadString('catalog.json'));
    } catch (_) {}
    final cached = _prefs.getString('catalog');
    if (cached != null) {
      try {
        _apply(cached);
      } catch (_) {}
    }
    try {
      (jsonDecode(_prefs.getString('cart') ?? '{}') as Map).forEach((k, v) => cart['$k'] = v as int);
      favorites.addAll(_prefs.getStringList('favorites') ?? []);
      orders.addAll((jsonDecode(_prefs.getString('orders') ?? '[]') as List).cast<Map<String, dynamic>>());
    } catch (_) {}
  }

  /// Parses everything first so a broken file never replaces a good catalog.
  void _apply(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final list = [for (final p in j['products'] as List) Product.fromJson(p as Map<String, dynamic>)];
    final storeInfo = j['store'] as Map<String, dynamic>;
    products = list;
    info = storeInfo;
    demo = j['demo'] == true;
  }

  Future<void> refresh() async {
    if (catalogUrl.isEmpty) return;
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse(catalogUrl));
      final response = await request.close().timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) throw const HttpException('unavailable');
      final raw = await response.transform(utf8.decoder).join().timeout(const Duration(seconds: 12));
      _apply(raw);
      await _prefs.setString('catalog', raw);
      offline = false;
    } catch (_) {
      offline = true;
    } finally {
      client.close(force: true);
      notifyListeners();
    }
  }

  String text(String key) => '${info[key] ?? ''}'.trim();
  double number(String key) => (info[key] is num) ? (info[key] as num).toDouble() : 0;

  Product? product(String id) => products.where((p) => p.id == id).firstOrNull;

  List<(Product, int)> get lines => [
        for (final e in cart.entries)
          if (product(e.key) case final p? when p.available) (p, e.value)
      ];
  int get count => lines.fold(0, (s, l) => s + l.$2);
  double get subtotal => lines.fold(0.0, (s, l) => s + l.$1.price * l.$2);
  double get delivery => number('delivery_fee');
  double get total => subtotal + delivery;

  void setQty(String id, int qty) {
    qty <= 0 ? cart.remove(id) : cart[id] = qty > 99 ? 99 : qty;
    notifyListeners();
    _prefs.setString('cart', jsonEncode(cart));
  }

  void toggleFavorite(String id) {
    favorites.contains(id) ? favorites.remove(id) : favorites.add(id);
    notifyListeners();
    _prefs.setStringList('favorites', favorites.toList());
  }

  String saved(String key) => _prefs.getString('customer_$key') ?? '';
  Future<void> remember(String key, String value) => _prefs.setString('customer_$key', value);

  Future<void> completeOrder() async {
    orders.insert(0, {
      'date': DateTime.now().toIso8601String(),
      'total': total,
      'items': [
        for (final (p, q) in lines) {'id': p.id, 'name': p.name, 'qty': q}
      ],
    });
    if (orders.length > 30) orders.removeLast();
    cart.clear();
    notifyListeners();
    await _prefs.setString('cart', '{}');
    await _prefs.setString('orders', jsonEncode(orders));
  }

  /// Adds an old order's items back; returns how many are no longer available.
  int reorder(Map<String, dynamic> order) {
    var missing = 0;
    for (final i in order['items'] as List) {
      final p = product(i['id'] as String);
      if (p == null || !p.available) {
        missing++;
      } else {
        setQty(p.id, i['qty'] as int);
      }
    }
    return missing;
  }
}
