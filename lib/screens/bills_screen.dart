import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/database/local_db_queries.dart';
import '../core/i18n.dart';
import '../core/pdf_report.dart';
import '../core/sync/sync_service.dart';
import '../core/theme.dart';
import '../core/util.dart';
import 'checkout_screen.dart' show shareBillWhatsApp;

/// Purane bills ki list
class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Bills'))),
      body: ValueListenableBuilder<int>(
        valueListenable: SyncService.instance.dataVersion,
        builder: (_, __, ___) => FutureBuilder<List<Map<String, Object?>>>(
          future: LocalDb.instance.bills(AuthService.uid),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data!;
            if (list.isEmpty) return const Center(child: Text('Abhi koi bill nahi'));
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final b = list[i];
                final udhaar = b['payment_type'] == 'udhaar';
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: udhaar ? const Color(0xFFFFDBCF) : AppColors.greenContainer,
                      child: Icon(udhaar ? Icons.menu_book : Icons.payments, color: udhaar ? AppColors.orange : AppColors.green),
                    ),
                    title: Text('#${b['bill_no']}  ${(b['customer_name'] as String?)?.isNotEmpty == true ? '• ${b['customer_name']}' : '• Walk-in'}'),
                    subtitle: Text('${fmtDate('${b['bill_date']}')} • ${udhaar ? tr('Udhaar') : tr('Cash')}'),
                    trailing: Text(money(b['total'] as num), style: const TextStyle(fontWeight: FontWeight.bold)),
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => BillDetailScreen(billId: '${b['id']}'))),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class BillDetailScreen extends StatelessWidget {
  final String billId;
  const BillDetailScreen({super.key, required this.billId});

  Future<Map<String, Object?>> _load() async => {
        'bill': await LocalDb.instance.billById(billId),
        'items': await LocalDb.instance.billItems(billId),
        'customers': await LocalDb.instance.customersWithBalance(AuthService.uid),
      };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, Object?>>(
      future: _load(),
      builder: (context, snap) {
        if (!snap.hasData) return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
        final bill = snap.data!['bill'] as Map<String, Object?>?;
        if (bill == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Bill nahi mila')));
        final items = snap.data!['items'] as List<Map<String, Object?>>;
        final customers = snap.data!['customers'] as List<Map<String, Object?>>;
        final disc = (bill['discount'] as num).toDouble();
        return Scaffold(
          appBar: AppBar(title: Text('Bill #${bill['bill_no']}')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            Text(fmtDate('${bill['bill_date']}')),
            if ((bill['customer_name'] as String?)?.isNotEmpty == true) Text('Customer: ${bill['customer_name']}'),
            const SizedBox(height: 12),
            ...items.map((i) => Card(
                  child: ListTile(
                    title: Text('${i['name']}'),
                    subtitle: Text('${money(i['price'] as num)} x ${i['qty']}'),
                    trailing: Text(money(i['line_total'] as num), style: const TextStyle(fontWeight: FontWeight.bold)),
                  ),
                )),
            if (disc > 0) ListTile(title: const Text('Discount'), trailing: Text('- ${money(disc)}')),
            ListTile(
              title: Text(tr('Kul Bill'), style: const TextStyle(fontWeight: FontWeight.bold)),
              trailing: Text(money(bill['total'] as num),
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.orange)),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => PdfReport.receipt(shop: AuthService.shopName, bill: bill, items: items),
              icon: const Icon(Icons.print),
              label: Text(tr('Print Parchee')),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.whatsapp),
              onPressed: () => shareBillWhatsApp(bill, items, customers),
              icon: const Icon(Icons.chat),
              label: Text(tr('WhatsApp Bill')),
            ),
          ]),
        );
      },
    );
  }
}
