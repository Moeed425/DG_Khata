import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/i18n.dart';
import '../core/pdf_report.dart';
import '../core/sync/sync_service.dart';
import '../core/theme.dart';
import '../core/util.dart';

class ReportsScreen extends StatelessWidget {
  const ReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: SyncService.instance.dataVersion,
      builder: (_, __, ___) => FutureBuilder<List<Map<String, Object?>>>(
        future: LocalDb.instance.customersWithBalance(AuthService.uid),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = snap.data!.where((c) => (c['balance'] as num) != 0).toList()
            ..sort((a, b) => (b['balance'] as num).compareTo(a['balance'] as num));
          final total = list.fold<double>(0, (s, c) => s + (c['balance'] as num).toDouble());
          return ListView(padding: const EdgeInsets.all(16), children: [
            Card(
              color: AppColors.greenContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('Total Udhaar Lena')),
                  Text(money(total), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.green)),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: list.isEmpty
                  ? null
                  : () => PdfReport.allCustomers(shop: AuthService.shopName, customers: list),
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(tr('PDF Report')),
            ),
            const SizedBox(height: 12),
            ...list.map((c) => Card(
                  child: ListTile(
                    title: Text('${c['name']}'),
                    subtitle: Text('${c['phone'] ?? ''}'),
                    trailing: Text(money(c['balance'] as num),
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.orange)),
                  ),
                )),
          ]);
        },
      ),
    );
  }
}
