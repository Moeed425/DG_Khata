import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/i18n.dart';
import '../core/sync/sync_service.dart';
import '../core/theme.dart';
import '../core/util.dart';
import 'customers_screen.dart' show CustomerDetailScreen;

/// Khata tab: naam likh kar customer dhoondein, phir udhaar/wapas entry
class KhataEntryScreen extends StatefulWidget {
  const KhataEntryScreen({super.key});
  @override
  State<KhataEntryScreen> createState() => _KhataEntryScreenState();
}

class _KhataEntryScreenState extends State<KhataEntryScreen> {
  String _type = 'udhaar';
  Map<String, Object?>? _customer; // chuna hua customer
  List<Map<String, Object?>> _all = [];
  String _q = '';
  DateTime _date = DateTime.now();
  final _search = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<void> _loadCustomers() async {
    final c = await LocalDb.instance.customersWithBalance(AuthService.uid);
    if (!mounted) return;
    setState(() {
      _all = c;
      // chuna hua customer ka balance taaza karo
      if (_customer != null) {
        final id = _customer!['id'];
        final m = c.where((x) => x['id'] == id);
        _customer = m.isEmpty ? null : m.first;
      }
    });
  }

  Future<void> _save() async {
    final v = double.tryParse(_amount.text.trim());
    if (_customer == null) return snack(context, 'Pehle customer chunein', error: true);
    if (v == null || v <= 0) return snack(context, 'Sahi raqam likhein', error: true);
    final now = DateTime.now();
    final when = DateTime(_date.year, _date.month, _date.day, now.hour, now.minute, now.second).toUtc();
    await LocalDb.instance.insert('khata_entries', {
      'user_id': AuthService.uid,
      'customer_id': _customer!['id'],
      'type': _type,
      'amount': v,
      'note': _note.text.trim(),
      'entry_date': when.toIso8601String(),
    });
    await SyncService.instance.afterLocalWrite();
    _amount.clear();
    _note.clear();
    await _loadCustomers();
    if (mounted) snack(context, 'Entry save ho gayi');
  }

  Widget _picker() {
    // Customer chun liya: card dikhao
    if (_customer != null) {
      final c = _customer!;
      final b = (c['balance'] as num).toDouble();
      return Card(
        color: const Color(0xFFFFF1EC),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFFFFDBCF),
            child: Text('${c['name']}'.substring(0, 1).toUpperCase()),
          ),
          title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${c['phone'] ?? ''}  •  ${tr('Kul Baaqi')}: ${money(b)}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            IconButton(
              tooltip: tr('Hisab History'),
              icon: const Icon(Icons.menu_book, color: AppColors.orange),
              onPressed: () async {
                await Navigator.push(context,
                    MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: '${c['id']}')));
                _loadCustomers();
              },
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: () => setState(() {
                _customer = null;
                _search.clear();
                _q = '';
              }),
            ),
          ]),
        ),
      );
    }

    // Naam se search
    final matches = _all
        .where((c) => '${c['name']} ${c['phone'] ?? ''}'.toLowerCase().contains(_q))
        .take(6)
        .toList();
    return Column(children: [
      TextField(
        controller: _search,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: '${tr('Search')} (${tr('Customer')} ${tr('Name')} / ${tr('Phone')})',
          suffixIcon: _q.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    _search.clear();
                    _q = '';
                  }),
                ),
        ),
        onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
      ),
      const SizedBox(height: 6),
      if (_all.isEmpty)
        const Padding(padding: EdgeInsets.all(12), child: Text('Pehle Customer tab me customer add karein.'))
      else if (matches.isEmpty)
        const Padding(padding: EdgeInsets.all(12), child: Text('Is naam ka koi customer nahi mila'))
      else
        ...matches.map((c) {
          final b = (c['balance'] as num).toDouble();
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 3),
            child: ListTile(
              dense: true,
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: const Color(0xFFFFDBCF),
                child: Text('${c['name']}'.substring(0, 1).toUpperCase()),
              ),
              title: Text('${c['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${c['phone'] ?? ''}'),
              trailing: Text(money(b),
                  style: TextStyle(fontWeight: FontWeight.bold, color: b > 0 ? AppColors.orange : AppColors.green)),
              onTap: () => setState(() => _customer = c),
            ),
          );
        }),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(tr('Nayi Entry'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _picker(),
      const SizedBox(height: 12),
      SegmentedButton<String>(
        segments: [
          ButtonSegment(value: 'udhaar', label: Text(tr('Udhaar Do')), icon: const Icon(Icons.arrow_upward)),
          ButtonSegment(value: 'wapas', label: Text(tr('Wapas Lo')), icon: const Icon(Icons.arrow_downward)),
        ],
        selected: {_type},
        onSelectionChanged: (s) => setState(() => _type = s.first),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _amount,
        keyboardType: TextInputType.number,
        style: TextStyle(
            fontSize: 28, fontWeight: FontWeight.bold, color: _type == 'udhaar' ? AppColors.orange : AppColors.green),
        decoration: InputDecoration(labelText: '${tr('Amount')} (Rs.)'),
      ),
      const SizedBox(height: 12),
      TextField(controller: _note, decoration: InputDecoration(labelText: tr('Note'))),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: () async {
          final d = await showDatePicker(
              context: context, initialDate: _date, firstDate: DateTime(2020), lastDate: DateTime.now());
          if (d != null) setState(() => _date = d);
        },
        icon: const Icon(Icons.calendar_today),
        label: Text(fmtDate(_date.toIso8601String())),
      ),
      const SizedBox(height: 20),
      FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: Text(tr('Save'))),
    ]);
  }
}
