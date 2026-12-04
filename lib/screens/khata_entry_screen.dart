import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/i18n.dart';
import '../core/sync/sync_service.dart';
import '../core/theme.dart';
import '../core/util.dart';

/// Khata tab: kisi bhi customer ko jaldi udhaar/wapas entry
class KhataEntryScreen extends StatefulWidget {
  const KhataEntryScreen({super.key});
  @override
  State<KhataEntryScreen> createState() => _KhataEntryScreenState();
}

class _KhataEntryScreenState extends State<KhataEntryScreen> {
  String _type = 'udhaar';
  String? _customerId;
  DateTime _date = DateTime.now();
  final _amount = TextEditingController();
  final _note = TextEditingController();

  Future<void> _save() async {
    final v = double.tryParse(_amount.text.trim());
    if (_customerId == null) return snack(context, 'Customer chunein', error: true);
    if (v == null || v <= 0) return snack(context, 'Sahi raqam likhein', error: true);
    final now = DateTime.now();
    final when = DateTime(_date.year, _date.month, _date.day, now.hour, now.minute, now.second).toUtc();
    await LocalDb.instance.insert('khata_entries', {
      'user_id': AuthService.uid,
      'customer_id': _customerId,
      'type': _type,
      'amount': v,
      'note': _note.text.trim(),
      'entry_date': when.toIso8601String(),
    });
    await SyncService.instance.afterLocalWrite();
    _amount.clear();
    _note.clear();
    if (mounted) snack(context, 'Entry save ho gayi');
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text(tr('Nayi Entry'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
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
        style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: _type == 'udhaar' ? AppColors.orange : AppColors.green),
        decoration: InputDecoration(labelText: '${tr('Amount')} (Rs.)'),
      ),
      const SizedBox(height: 12),
      FutureBuilder<List<Map<String, Object?>>>(
        future: LocalDb.instance.customersWithBalance(AuthService.uid),
        builder: (_, snap) {
          final list = snap.data ?? [];
          return DropdownButtonFormField<String>(
            value: _customerId,
            isExpanded: true,
            decoration: InputDecoration(labelText: tr('Customer')),
            items: list
                .map((c) => DropdownMenuItem(value: '${c['id']}', child: Text('${c['name']} (${c['phone'] ?? ''})')))
                .toList(),
            onChanged: (v) => setState(() => _customerId = v),
          );
        },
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
