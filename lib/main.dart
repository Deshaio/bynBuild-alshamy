import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'cart.dart';
import 'shop.dart';
import 'store.dart';
import 'widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await store.init();
  runApp(const App());
  store.refresh();
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final rounded = OutlineInputBorder(
        borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFF2CFCF)));
    return MaterialApp(
      title: 'سوبر ماركت الشامي',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: red, primary: red, surface: Colors.white),
        scaffoldBackgroundColor: const Color(0xFFFCF8F8),
        appBarTheme: const AppBarTheme(backgroundColor: red, foregroundColor: Colors.white, centerTitle: true),
        inputDecorationTheme:
            InputDecorationTheme(filled: true, fillColor: Colors.white, border: rounded, enabledBorder: rounded),
      ),
      home: const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final cartIcon = TweenAnimationBuilder<double>(
            key: ValueKey(store.count),
            tween: Tween(begin: 1.35, end: 1),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutBack,
            builder: (_, v, c) => Transform.scale(scale: v, child: c),
            child: Badge(
                isLabelVisible: store.count > 0,
                label: Text('${store.count}'),
                child: const Icon(Icons.shopping_cart_outlined)),
          );
          return Scaffold(
            appBar: AppBar(title: Text(['سوبر ماركت الشامي', 'السلة', 'طلباتي', 'المحل'][index])),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: switch (index) {
                    0 => const ShopPage(),
                    1 => const CartPage(),
                    2 => OrdersPage(openCart: () => setState(() => index = 1)),
                    _ => const InfoPage(),
                  },
                ),
              ),
            ),
            bottomNavigationBar: NavigationBar(
              backgroundColor: Colors.white,
              indicatorColor: blush,
              selectedIndex: index,
              onDestinationSelected: (i) => setState(() => index = i),
              destinations: [
                const NavigationDestination(icon: Icon(Icons.storefront), label: 'التسوق'),
                NavigationDestination(icon: cartIcon, label: 'السلة'),
                const NavigationDestination(icon: Icon(Icons.receipt_long), label: 'طلباتي'),
                const NavigationDestination(icon: Icon(Icons.info_outline), label: 'المحل'),
              ],
            ),
          );
        },
      );
}

class OrdersPage extends StatelessWidget {
  const OrdersPage({super.key, required this.openCart});
  final VoidCallback openCart;

  @override
  Widget build(BuildContext context) {
    if (store.orders.isEmpty) return const Empty(Icons.receipt_long, 'لسه معملتش أي طلب');
    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final o in store.orders)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  '${(o['date'] as String).substring(0, 16).replaceFirst('T', ' ')} • ${money(o['total'] as num)}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text([for (final i in o['items'] as List) '${i['qty']} × ${i['name']}'].join('، ')),
              TextButton.icon(
                onPressed: () {
                  final missing = store.reorder(o);
                  if (missing > 0) toast(context, 'أصناف غير متوفرة حاليًا: $missing');
                  openCart();
                },
                icon: const Icon(Icons.replay),
                label: const Text('اطلب تاني (بالأسعار الحالية)'),
              ),
            ]),
          ),
        ),
    ]);
  }
}

class InfoPage extends StatelessWidget {
  const InfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    Future<void> open(String url) async {
      if (!await openLink(url) && context.mounted) toast(context, 'تعذر فتح الرابط');
    }

    Widget tile(IconData icon, String title, String value, [VoidCallback? onTap]) => Card(
          child: ListTile(
            leading: Icon(icon, color: red),
            title: Text(title),
            subtitle: Text(value.isEmpty ? 'لم يُضف بعد' : value),
            onTap: value.isEmpty ? null : onTap,
          ),
        );

    final phone = store.text('phone'), wa = store.text('whatsapp'), address = store.text('address');
    return ListView(padding: const EdgeInsets.all(12), children: [
      const CircleAvatar(radius: 48, backgroundColor: red, child: Icon(Icons.shopping_basket, size: 48, color: Colors.white)),
      const SizedBox(height: 12),
      Text(store.text('name'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: darkRed)),
      const SizedBox(height: 16),
      tile(Icons.call, 'اتصل بنا', phone, (01275233784) => open('tel:${Uri.encodeComponent(latinDigits(phone))}')),
      tile(Icons.chat, 'واتساب', wa, (+201275233784) => open('https://wa.me/${waNumber(wa)}')),
      tile(Icons.location_on, 'العنوان', address,
          () => open('https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(address)}')),
      tile(Icons.access_time, 'مواعيد العمل', store.text('hours')),
    ]);
  }
}
