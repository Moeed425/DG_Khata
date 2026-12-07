import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/database/local_db_queries.dart';
import '../core/i18n.dart';
import '../core/pdf_report.dart';
import '../core/sync/sync_service.dart';
import '../core/theme.dart';
import '../core/util.dart';
import 'home_shell.dart' show EntryTile;

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _searchCtrl = TextEditingController();
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: Text(tr('Add Customer')),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const AddCustomerScreen()));
          setState(() {});
        },
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchCtrl,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: '${tr('Search')} (${tr('Name')} / ${tr('Phone')})',
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _searchCtrl.clear();
                        _q = '';
                      }),
                    ),
            ),
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: ValueListenableBuilder<int>(
            valueListenable: SyncService.instance.dataVersion,
            builder: (_, __, ___) => FutureBuilder<List<Map<String, Object?>>>(
              future: LocalDb.instance.customersWithBalance(AuthService.uid),
              builder: (context, snap) {
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());
                final list = snap.data!
                    .where((c) => '${c['name']} ${c['phone'] ?? ''}'.toLowerCase().contains(_q))
                    .toList();
                if (list.isEmpty) return const Center(child: Text('Koi customer nahi'));
                return ListView.builder(
                  padding: const EdgeInsets.only(bottom: 90),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final c = list[i];
                    final b = (c['balance'] as num).toDouble();
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: const Color(0xFFFFDBCF),
                          child: Text('${c['name']}'.substring(0, 1).toUpperCase()),
                        ),
                        title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('${c['phone'] ?? ''}'),
                        trailing: Text(money(b),
                            style: TextStyle(fontWeight: FontWeight.bold, color: b > 0 ? AppColors.orange : AppColors.green)),
                        onTap: () async {
                          await Navigator.push(context,
                              MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: '${c['id']}')));
                          setState(() {});
                        },
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class AddCustomerScreen extends StatefulWidget {
  const AddCustomerScreen({super.key});
  @override
  State<AddCustomerScreen> createState() => _AddCustomerScreenState();
}

class _AddCustomerScreenState extends State<AddCustomerScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      snack(context, 'Naam likhein', error: true);
      return;
    }
    await LocalDb.instance.insert('customers', {
      'user_id': AuthService.uid,
      'name': _name.text.trim(),
      'phone': _phone.text.trim(),
      'address': _address.text.trim(),
    });
    await SyncService.instance.afterLocalWrite();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Add Customer'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(controller: _name, decoration: InputDecoration(labelText: tr('Name'))),
        const SizedBox(height: 12),
        TextField(controller: _phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: tr('Phone'))),
        const SizedBox(height: 12),
        TextField(controller: _address, decoration: InputDecoration(labelText: tr('Address'))),
        const SizedBox(height: 24),
        FilledButton(onPressed: _save, child: Text(tr('Save'))),
      ]),
    );
  }
}

class CustomerDetailScreen extends StatefulWidget {
  final String customerId;
  const CustomerDetailScreen({super.key, required this.customerId});
  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  Future<Map<String, Object?>> _load() async {
    final db = LocalDb.instance;
    return {
      'customer': await db.customerById(widget.customerId),
      'balance': await db.customerBalance(widget.customerId),
      'entries': await db.entriesOf(widget.customerId),
    };
  }

  Future<void> _addEntry(String type) async {
    final amount = TextEditingController();
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(type == 'udhaar' ? tr('Udhaar Do') : tr('Wapas Lo')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: amount, autofocus: true, keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: '${tr('Amount')} (Rs.)')),
          const SizedBox(height: 12),
          TextField(controller: note, decoration: InputDecoration(labelText: tr('Note'))),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(100, 44)),
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Save')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final v = double.tryParse(amount.text.trim());
    if (v == null || v <= 0) {
      if (mounted) snack(context, 'Sahi raqam likhein', error: true);
      return;
    }
    await LocalDb.instance.insert('khata_entries', {
      'user_id': AuthService.uid,
      'customer_id': widget.customerId,
      'type': type,
      'amount': v,
      'note': note.text.trim(),
      'entry_date': LocalDb.now(),
    });
    await SyncService.instance.afterLocalWrite();
    if (mounted) setState(() {});
  }

  Future<void> _whatsapp(Map<String, Object?> c, double balance) async {
    final phone = waPhone('${c['phone'] ?? ''}');
    if (phone.isEmpty) {
      snack(context, 'Customer ka phone number nahi hai', error: true);
      return;
    }
    final msg = 'Assalam o Alaikum ${c['name']}, ${AuthService.shopName} se aap ka ${money(balance)} baaqi hai. '
        'Meherbani karke jald ada kar dein. Shukriya.';
    final uri = Uri.parse('https://wa.me/$phone?text=${Uri.encodeComponent(msg)}');
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, Object?>>(
      future: _load(),
      builder: (context, snap) {
        if (!snap.hasData) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
        final c = snap.data!['customer'] as Map<String, Object?>?;
        if (c == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Customer nahi mila')));
        final balance = snap.data!['balance'] as double;
        final entries = snap.data!['entries'] as List<Map<String, Object?>>;
        return Scaffold(
          appBar: AppBar(
            title: Text('${c['name']}'),
            actions: [
              IconButton(
                icon: const Icon(Icons.picture_as_pdf),
                onPressed: () => PdfReport.customerStatement(
                    shop: AuthService.shopName, customer: c, entries: entries, balance: balance),
              ),
              IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () async {
                  final sure = await showDialog<bool>(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text(tr('Delete')),
                      content: const Text('Customer aur uska hisab hata diya jayega. Pakka?'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
                        TextButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Delete'))),
                      ],
                    ),
                  );
                  if (sure == true) {
                    await LocalDb.instance.softDelete('customers', widget.customerId);
                    await SyncService.instance.afterLocalWrite();
                    if (context.mounted) Navigator.pop(context);
                  }
                },
              ),
            ],
          ),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Card(
              color: balance > 0 ? const Color(0xFFFFDBCF) : AppColors.greenContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${c['phone'] ?? ''}'),
                  const SizedBox(height: 8),
                  Text('${tr('Kul Baaqi')} (${tr('Aap ne lena hai')})'),
                  Text(money(balance), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.whatsapp),
              onPressed: () => _whatsapp(c, balance),
              icon: const Icon(Icons.chat),
              label: Text(tr('WhatsApp Reminder Bhejein')),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.orange),
                  onPressed: () => _addEntry('udhaar'),
                  icon: const Icon(Icons.arrow_upward),
                  label: Text(tr('Udhaar Do')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.green),
                  onPressed: () => _addEntry('wapas'),
                  icon: const Icon(Icons.arrow_downward),
                  label: Text(tr('Wapas Lo')),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            Text(tr('Hisab History'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (entries.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Abhi koi entry nahi')),
            ...entries.map((e) => EntryTile(entry: e)),
          ]),
        );
      },
    );
  }
}
