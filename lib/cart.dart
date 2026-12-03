import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'store.dart';
import 'widgets.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final lines = store.lines;
    if (lines.isEmpty) return const Empty(Icons.shopping_cart_outlined, 'السلة فاضية، ابدأ التسوق');
    final minimum = store.number('min_order');
    final short = minimum - store.subtotal;

    Widget row(String label, double value, {bool bold = false}) {
      final style = TextStyle(fontSize: bold ? 20 : 15, fontWeight: bold ? FontWeight.bold : null);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [Text(label, style: style), Text(money(value), style: style)]),
      );
    }

    return ListView(padding: const EdgeInsets.all(12), children: [
      for (final (p, q) in lines)
        Dismissible(
          key: ValueKey(p.id),
          background: const Card(color: red, child: Icon(Icons.delete, color: Colors.white)),
          onDismissed: (_) => store.setQty(p.id, 0),
          child: Card(
            child: ListTile(
              leading: Text(p.emoji, style: const TextStyle(fontSize: 30)),
              title: Text(p.name),
              subtitle: Text('${p.unit} • ${money(p.price * q)}'),
              trailing: SizedBox(width: 120, child: QtyButton(p)),
            ),
          ),
        ),
      const SizedBox(height: 8),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            row('المنتجات', store.subtotal),
            if (store.delivery > 0) row('التوصيل', store.delivery),
            const Divider(),
            row('الإجمالي', store.total, bold: true),
            if (store.delivery == 0) const Text('رسوم التوصيل يحددها المحل', style: TextStyle(color: Colors.grey)),
          ]),
        ),
      ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: short > 0
            ? null
            : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutPage())),
        child: Text(short > 0 ? 'باقي ${money(short)} على الحد الأدنى' : 'إتمام الطلب'),
      ),
    ]);
  }
}

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: store.saved('name'));
  late final phone = TextEditingController(text: store.saved('phone'));
  late final address = TextEditingController(text: store.saved('address'));
  final notes = TextEditingController();
  static const payment = 'كاش عند الاستلام';
  bool busy = false;

  @override
  void dispose() {
    for (final c in [name, phone, address, notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String message() => [
        'طلب جديد من تطبيق ${store.text('name')}',
        '',
        for (final (p, q) in store.lines) '• $q × ${p.name} (${p.unit}) = ${money(p.price * q)}',
        '',
        if (store.delivery > 0) 'التوصيل: ${money(store.delivery)}',
        'الإجمالي: ${money(store.total)}',
        'الدفع: $payment',
        '',
        'الاسم: ${name.text.trim()}',
        'الموبايل: ${phone.text.trim()}',
        'العنوان: ${address.text.trim()}',
        if (notes.text.trim().isNotEmpty) 'ملاحظات: ${notes.text.trim()}',
      ].join('\n');

  Future<void> send() async {
    if (!form.currentState!.validate() || store.lines.isEmpty) return;
    setState(() => busy = true);
    await store.remember('name', name.text.trim());
    await store.remember('phone', phone.text.trim());
    await store.remember('address', address.text.trim());
    final number = waNumber(store.text('whatsapp'));
    final text = message();
    final opened =
        number.isNotEmpty && await openLink('https://wa.me/$number?text=${Uri.encodeComponent(text)}');
    if (!mounted) return;
    setState(() => busy = false);
    if (!opened) {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) {
        toast(context,
            number.isEmpty ? 'رقم واتساب المحل لم يُضف بعد، تم نسخ الطلب' : 'تعذر فتح واتساب، تم نسخ الطلب');
      }
      return;
    }
    await store.completeOrder();
    if (!mounted) return;
    toast(context, 'اضغط إرسال في واتساب لتأكيد طلبك');
    Navigator.pop(context);
  }

  Widget field(TextEditingController c, String label, IconData icon,
          {TextInputType? type, String? Function(String?)? check}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: type,
          validator: check,
          decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        ),
      );

  String? filled(String? v) => (v ?? '').trim().isEmpty ? 'مطلوب' : null;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('بيانات التوصيل')),
        body: SafeArea(
          child: Form(
            key: form,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                field(name, 'الاسم', Icons.person, check: filled),
                field(phone, 'رقم الموبايل', Icons.phone,
                    type: TextInputType.phone,
                    check: (v) => latinDigits(v ?? '').replaceAll(RegExp(r'\D'), '').length >= 10
                        ? null
                        : 'اكتب رقم صحيح'),
                field(address, 'العنوان بالتفصيل', Icons.location_on, check: filled),
                field(notes, 'ملاحظات (اختياري)', Icons.edit_note),
                const Text('الدفع: $payment', textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: busy ? null : send,
                  icon: busy
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.send),
                  label: Text('إرسال الطلب على واتساب • ${money(store.total)}'),
                ),
              ]),
            ),
          ),
        ),
      );
}
