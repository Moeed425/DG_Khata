import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/database/local_db_queries.dart';
import '../core/i18n.dart';
import '../core/pos_service.dart';
import '../core/theme.dart';
import '../core/util.dart';
import 'bills_screen.dart';
import 'checkout_screen.dart';
import 'products_screen.dart' show ProductImage;

/// Quick Bill (POS): samaan chunein -> Checkout
class PosScreen extends StatefulWidget {
  const PosScreen({super.key});
  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final Map<String, CartItem> _cart = {};
  List<Map<String, Object?>> _products = [];
  String _q = '';

  @override
  void initState() {
    super.initState();
    LocalDb.instance.products(AuthService.uid).then((p) {
      if (mounted) setState(() => _products = p);
    });
  }

  double get _total => _cart.values.fold(0.0, (s, i) => s + i.total);
  int get _count => _cart.values.fold(0, (s, i) => s + i.qty);

  void _add(Map<String, Object?> p) {
    final id = '${p['id']}';
    setState(() {
      final ex = _cart[id];
      if (ex != null) {
        ex.qty++;
      } else {
        _cart[id] = CartItem(productId: id, name: '${p['name']}', price: (p['price'] as num).toDouble());
      }
    });
  }

  void _minus(String id) {
    setState(() {
      final ex = _cart[id];
      if (ex == null) return;
      ex.qty--;
      if (ex.qty <= 0) _cart.remove(id);
    });
  }

  Future<void> _addCustom() async {
    final name = TextEditingController();
    final price = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Custom item'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, autofocus: true, decoration: InputDecoration(labelText: tr('Name'))),
          const SizedBox(height: 12),
          TextField(controller: price, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: '${tr('Price')} (Rs.)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Save'))),
        ],
      ),
    );
    final p = double.tryParse(price.text.trim());
    if (ok == true && name.text.trim().isNotEmpty && p != null && p > 0) {
      setState(() => _cart['custom_${DateTime.now().microsecondsSinceEpoch}'] =
          CartItem(name: name.text.trim(), price: p));
    }
  }

  Future<void> _checkout() async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => CheckoutScreen(items: _cart.values.toList())),
    );
    if (done == true && mounted) {
      // bill ban gaya: cart khali, stock dobara load
      final p = await LocalDb.instance.products(AuthService.uid);
      setState(() {
        _cart.clear();
        _products = p;
      });
    } else if (mounted) {
      setState(() => _cart.removeWhere((_, i) => i.qty <= 0)); // checkout me qty badli ho sakti hai
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = _products.where((p) => '${p['name']}'.toLowerCase().contains(_q)).toList();
    final customs = _cart.entries.where((e) => e.value.productId == null).toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(tr('Quick Bill')),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: tr('Bills'),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BillsScreen())),
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Row(children: [
            Expanded(
              child: TextField(
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: tr('Search')),
                onChanged: (v) => setState(() => _q = v.toLowerCase()),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              style: IconButton.styleFrom(backgroundColor: AppColors.orange),
              onPressed: _addCustom,
              icon: const Icon(Icons.add),
              tooltip: 'Custom item',
            ),
          ]),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 4, 12, 12), children: [
            ...customs.map((e) => _row(
                  leading: const CircleAvatar(child: Icon(Icons.edit)),
                  name: e.value.name,
                  sub: money(e.value.price),
                  id: e.key,
                  onAdd: () => setState(() => e.value.qty++),
                )),
            if (list.isEmpty && customs.isEmpty)
              const Padding(padding: EdgeInsets.all(32), child: Center(child: Text('Pehle Product tab me samaan add karein, ya + se custom item likhein.'))),
            ...list.map((p) => _row(
                  leading: ProductImage(product: p, size: 48),
                  name: '${p['name']}',
                  sub: '${money(p['price'] as num)}  •  ${tr('Stock')}: ${p['stock']}',
                  id: '${p['id']}',
                  onAdd: () => _add(p),
                )),
          ]),
        ),
      ]),
      bottomNavigationBar: _cart.isEmpty
          ? null
          : SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                color: Colors.white,
                child: Row(children: [
                  Expanded(
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${tr('Kul Bill')} ($_count)', style: const TextStyle(fontSize: 12)),
                      Text(money(_total), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.orange)),
                    ]),
                  ),
                  SizedBox(
                    width: 170,
                    child: FilledButton.icon(onPressed: _checkout, icon: const Icon(Icons.arrow_forward), label: const Text('Checkout')),
                  ),
                ]),
              ),
            ),
    );
  }

  Widget _row({
    required Widget leading,
    required String name,
    required String sub,
    required String id,
    required VoidCallback onAdd,
  }) {
    final item = _cart[id];
    return Card(
      child: ListTile(
        leading: leading,
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(sub),
        trailing: item == null
            ? FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(72, 40)),
                onPressed: onAdd,
                child: const Text('+ Add'),
              )
            : Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(icon: const Icon(Icons.remove_circle_outline), onPressed: () => _minus(id)),
                Text('${item.qty}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                IconButton(icon: const Icon(Icons.add_circle, color: AppColors.orange), onPressed: onAdd),
              ]),
      ),
    );
  }
}
