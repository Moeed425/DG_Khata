import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/database/local_db_queries.dart';
import '../core/i18n.dart';
import '../core/sync/sync_service.dart';
import '../core/theme.dart';
import '../core/update/update_service.dart';
import '../core/util.dart';
import '../core/widgets/online_badge.dart';
import 'bills_screen.dart';
import 'customers_screen.dart';
import 'khata_entry_screen.dart';
import 'pos_screen.dart';
import 'product_form_screen.dart';
import 'products_screen.dart';
import 'reports_screen.dart';
import 'settings_screen.dart';

/// Bottom navigation: Home | Customer | Product | Khata | Report
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => UpdateService.checkAndPrompt(context));
  }

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      DashboardTab(onGo: (i) => setState(() => _i = i)),
      const CustomersScreen(),
      const ProductsScreen(),
      const KhataEntryScreen(),
      const ReportsScreen(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(AuthService.shopName),
        actions: [
          const OnlineBadge(),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
        ],
      ),
      body: pages[_i],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _i,
        onDestinationSelected: (i) => setState(() => _i = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home), label: tr('Home')),
          NavigationDestination(icon: const Icon(Icons.group), label: tr('Customer')),
          NavigationDestination(icon: const Icon(Icons.inventory_2), label: tr('Product')),
          NavigationDestination(icon: const Icon(Icons.menu_book), label: tr('Khata')),
          NavigationDestination(icon: const Icon(Icons.bar_chart), label: tr('Report')),
        ],
      ),
    );
  }
}

class DashboardTab extends StatelessWidget {
  final void Function(int) onGo;
  const DashboardTab({super.key, required this.onGo});

  Future<Map<String, Object>> _load() async {
    final db = LocalDb.instance;
    final uid = AuthService.uid;
    return {
      'outstanding': await db.totalOutstanding(uid),
      'customers': await db.customerCount(uid),
      'today': await db.todayEntries(uid),
      'low': await db.lowStock(uid),
      'sales': await db.todaySales(uid),
    };
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: SyncService.instance.dataVersion,
      builder: (_, __, ___) => FutureBuilder<Map<String, Object>>(
        future: _load(),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final d = snap.data!;
          final today = d['today'] as List<Map<String, Object?>>;
          final low = d['low'] as List<Map<String, Object?>>;
          return ListView(padding: const EdgeInsets.all(16), children: [
            Card(
              color: AppColors.greenContainer,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tr('Total Udhaar Lena'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Text(money(d['outstanding'] as double),
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.green)),
                  Text(tr('Aap ne lena hai')),
                ]),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.group, color: AppColors.orange),
                title: Text(tr('Total Customers')),
                trailing: Text('${d['customers']}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                onTap: () => onGo(1),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.point_of_sale, color: AppColors.green),
                title: Text(tr('Aaj ki Sale')),
                trailing: Text(money(d['sales'] as double),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.green)),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BillsScreen())),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PosScreen())),
              icon: const Icon(Icons.receipt_long),
              label: Text(tr('Quick Bill (POS)')),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(child: _Action(Icons.add_circle, tr('Nayi Entry'), () => onGo(3))),
              const SizedBox(width: 12),
              Expanded(child: _Action(Icons.add_box, tr('Product Add'), () async {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductFormScreen()));
              })),
              const SizedBox(width: 12),
              Expanded(child: _Action(Icons.bar_chart, tr('Report Dekhein'), () => onGo(4))),
            ]),
            if (low.isNotEmpty) ...[
              const SizedBox(height: 16),
              Card(
                color: const Color(0xFFFFF3E0),
                child: ListTile(
                  leading: const Icon(Icons.warning, color: Color(0xFFB45309)),
                  title: Text('${tr('Low Stock Alert')} (${low.length})'),
                  subtitle: Text('${low.first['name']} • ${low.first['stock']}'),
                  onTap: () => onGo(2),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text(tr('Aaj ki Entry (Today)'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            if (today.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Aaj abhi koi entry nahi.')),
            ...today.map((e) => EntryTile(entry: e, title: '${e['customer_name']}')),
          ]);
        },
      ),
    );
  }
}

class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _Action(this.icon, this.label, this.onTap);
  @override
  Widget build(BuildContext context) => Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
            child: Column(children: [
              Icon(icon, color: AppColors.orange, size: 30),
              const SizedBox(height: 6),
              Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
          ),
        ),
      );
}

/// Ek khata entry ki row (Udhaar = orange "-", Wapas = green "+")
class EntryTile extends StatelessWidget {
  final Map<String, Object?> entry;
  final String? title;
  const EntryTile({super.key, required this.entry, this.title});

  @override
  Widget build(BuildContext context) {
    final udhaar = entry['type'] == 'udhaar';
    final note = (entry['note'] as String?) ?? '';
    final label = udhaar ? 'Udhaar Diya' : 'Cash Wapas Mila';
    return Card(
      child: ListTile(
        title: Text(title ?? (note.isEmpty ? label : note), style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${fmtDate('${entry['entry_date']}')} • $label${title != null && note.isNotEmpty ? ' ($note)' : ''}'),
        trailing: Text(
          '${udhaar ? '-' : '+'} ${money(entry['amount'] as num)}',
          style: TextStyle(fontWeight: FontWeight.bold, color: udhaar ? AppColors.orange : AppColors.green),
        ),
      ),
    );
  }
}
