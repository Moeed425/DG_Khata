import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/database/local_db_queries.dart';
import '../core/i18n.dart';
import '../core/pdf_report.dart';
import '../core/pos_service.dart';
import '../core/sync/sync_service.dart';
import '../core/theme.dart';
import '../core/util.dart';

/// Bill ka khulasa: customer (ya Walk-in), discount, Cash/Udhaar -> Save -> Parchee / WhatsApp
class CheckoutScreen extends StatefulWidget {
  final List<CartItem> items;
  const CheckoutScreen({super.key, required this.items});
  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _discount = TextEditingController();
  final _note = TextEditingController();
  String _payment = 'cash';
  String? _customerId; // null = Walk-in
  List<Map<String, Object?>> _customers = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    LocalDb.instance.customersWithBalance(AuthService.uid).then((c) {
      if (mounted) setState(() => _customers = c);
    });
  }

  double get _subtotal => widget.items.fold(0.0, (s, i) => s + i.total);
  double get _disc => double.tryParse(_discount.text.trim()) ?? 0;
  double get _total => (_subtotal - _disc).clamp(0, double.infinity).toDouble();

  Future<void> _save() async {
    if (widget.items.isEmpty) return;
    if (_payment == 'udhaar' && _customerId == null) {
      return snack(context, 'Udhaar bill ke liye customer chunein', error: true);
    }
    if (_disc > _subtotal) return snack(context, 'Discount bill se zyada hai', error: true);
    setState(() => _saving = true);
    String? name;
    if (_customerId != null) {
      name = '${_customers.firstWhere((c) => c['id'] == _customerId)['name']}';
    }
    final billId = await PosService.saveBill(
      items: widget.items,
      discount: _disc,
      paymentType: _payment,
      customerId: _customerId,
      customerName: name,
      note: _note.text.trim(),
    );
    await SyncService.instance.afterLocalWrite();
    if (!mounted) return;
    await _afterSave(billId);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> _afterSave(String billId) async {
    final bill = (await LocalDb.instance.billById(billId))!;
    final items = await LocalDb.instance.billItems(billId);
    if (!mounted) return;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: Text('Bill ${bill['bill_no']} save ho gaya'),
        content: Text('${tr('Kul Bill')}: ${money(bill['total'] as num)}'),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.print),
            label: Text(tr('Print Parchee')),
            onPressed: () => PdfReport.receipt(shop: AuthService.shopName, bill: bill, items: items),
          ),
          TextButton.icon(
            icon: const Icon(Icons.chat, color: AppColors.whatsapp),
            label: Text(tr('WhatsApp Bill')),
            onPressed: () => shareBillWhatsApp(bill, items, _customers),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
            onPressed: () => Navigator.pop(context),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        DropdownButtonFormField<String?>(
          value: _customerId,
          isExpanded: true,
          decoration: InputDecoration(labelText: tr('Customer')),
          items: [
            const DropdownMenuItem<String?>(value: null, child: Text('Walk-in Cash Customer')),
            ..._customers.map((c) => DropdownMenuItem<String?>(
                value: '${c['id']}', child: Text('${c['name']} (${c['phone'] ?? ''})'))),
          ],
          onChanged: (v) => setState(() => _customerId = v),
        ),
        const SizedBox(height: 12),
        SegmentedButton<String>(
          segments: [
            ButtonSegment(value: 'cash', label: Text(tr('Cash')), icon: const Icon(Icons.payments)),
            ButtonSegment(value: 'udhaar', label: Text(tr('Udhaar')), icon: const Icon(Icons.menu_book)),
          ],
          selected: {_payment},
          onSelectionChanged: (s) => setState(() => _payment = s.first),
        ),
        const SizedBox(height: 16),
        ...widget.items.map((i) => Card(
              child: ListTile(
                title: Text(i.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${money(i.price)} x ${i.qty}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    onPressed: i.qty > 1 ? () => setState(() => i.qty--) : null,
                  ),
                  Text('${i.qty}', style: const TextStyle(fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.add_circle, color: AppColors.orange),
                    onPressed: () => setState(() => i.qty++),
                  ),
                ]),
              ),
            )),
        const SizedBox(height: 8),
        TextField(
          controller: _discount,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Discount (Rs.)'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        TextField(controller: _note, decoration: InputDecoration(labelText: tr('Note'))),
        const SizedBox(height: 16),
        Card(
          color: AppColors.greenContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Subtotal'), Text(money(_subtotal))]),
              if (_disc > 0)
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [const Text('Discount'), Text('- ${money(_disc)}')]),
              const Divider(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(tr('Kul Bill'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                Text(money(_total), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.green)),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.check),
          label: const Text('Bill Save Karein'),
        ),
      ]),
    );
  }
}

/// WhatsApp par bill bhejna (customer ka number ho to seedha us ko)
Future<void> shareBillWhatsApp(
  Map<String, Object?> bill,
  List<Map<String, Object?>> items,
  List<Map<String, Object?>> customers,
) async {
  var phone = '';
  final cid = bill['customer_id'];
  if (cid != null) {
    for (final c in customers) {
      if (c['id'] == cid) phone = waPhone('${c['phone'] ?? ''}');
    }
  }
  final text = Uri.encodeComponent(PosService.billText(AuthService.shopName, bill, items));
  final uri = Uri.parse(phone.isEmpty ? 'https://wa.me/?text=$text' : 'https://wa.me/$phone?text=$text');
  await launchUrl(uri, mode: LaunchMode.externalApplication);
}
