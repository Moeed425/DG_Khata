import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/i18n.dart';
import '../core/util.dart';

/// Sirf Admin: saare users, block/unblock, image size limit, app version, force update
/// (Ye screen internet se chalti hai kyunke data Supabase me hota hai)
class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('Admin Panel')),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: [Tab(text: 'Users'), Tab(text: 'App Settings')],
          ),
        ),
        body: const TabBarView(children: [_UsersTab(), _SettingsTab()]),
      ),
    );
  }
}

SupabaseClient get _sb => Supabase.instance.client;

class _UsersTab extends StatefulWidget {
  const _UsersTab();
  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  late Future<List<Map<String, dynamic>>> _f = _load();
  Future<List<Map<String, dynamic>>> _load() =>
      _sb.from('dg_khata_users').select().order('created_at', ascending: false).then((v) => List<Map<String, dynamic>>.from(v));

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _f,
      builder: (context, snap) {
        if (snap.hasError) return const Center(child: Text('Users load nahi hue. Internet check karein.'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final users = snap.data!;
        return RefreshIndicator(
          onRefresh: () async => setState(() => _f = _load()),
          child: ListView.builder(
            itemCount: users.length,
            itemBuilder: (_, i) {
              final u = users[i];
              final admin = u['role'] == 'admin';
              final blocked = u['is_blocked'] == true;
              return ListTile(
                leading: CircleAvatar(child: Text('${u['email'] ?? '?'}'.substring(0, 1).toUpperCase())),
                title: Text('${u['email'] ?? ''}'),
                subtitle: Text('${u['shop_name'] ?? ''} • ${admin ? 'Admin' : 'Shopkeeper'}'),
                trailing: admin
                    ? null
                    : Switch(
                        value: blocked,
                        activeColor: Colors.red,
                        onChanged: (v) async {
                          try {
                            await _sb.from('dg_khata_users').update({'is_blocked': v}).eq('id', u['id']);
                            setState(() => _f = _load());
                          } catch (_) {
                            if (context.mounted) snack(context, 'Update nahi hua', error: true);
                          }
                        },
                      ),
              );
            },
          ),
        );
      },
    );
  }
}

class _SettingsTab extends StatefulWidget {
  const _SettingsTab();
  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  final _size = TextEditingController();
  final _version = TextEditingController();
  bool _force = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows = await _sb.from('dg_khata_app_settings').select().eq('app_name', 'dg_khata');
      final m = {for (final r in rows) r['key'] as String: r['value'] as String};
      _size.text = m['max_image_size_kb'] ?? '300';
      _version.text = m['app_version'] ?? '1.0.0';
      _force = m['force_update'] == 'true';
    } catch (_) {
      if (mounted) snack(context, 'Settings load nahi hui. Internet check karein.', error: true);
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final kb = int.tryParse(_size.text.trim());
    if (kb == null || kb < 50 || kb > 5000) {
      return snack(context, 'Image size 50 se 5000 KB ke darmiyan likhein', error: true);
    }
    try {
      await _sb.from('dg_khata_app_settings').upsert([
        {'app_name': 'dg_khata', 'key': 'max_image_size_kb', 'value': '$kb'},
        {'app_name': 'dg_khata', 'key': 'app_version', 'value': _version.text.trim()},
        {'app_name': 'dg_khata', 'key': 'force_update', 'value': _force ? 'true' : 'false'},
      ], onConflict: 'app_name,key');
      await Hive.box('settings').put('max_image_size_kb', kb);
      if (mounted) snack(context, 'Settings save ho gayi');
    } catch (_) {
      if (mounted) snack(context, 'Save nahi hui', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Center(child: CircularProgressIndicator());
    return ListView(padding: const EdgeInsets.all(16), children: [
      TextField(
        controller: _size,
        keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'Max image size (KB)', helperText: 'Default 300. Kabhi bhi badal sakte hain.'),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _version,
        decoration: const InputDecoration(labelText: 'Minimum app version', helperText: 'Jaise 1.0.1 (force update ke liye)'),
      ),
      SwitchListTile(
        title: const Text('Force Update'),
        subtitle: const Text('ON: purana version update kiye baghair nahi chalega'),
        value: _force,
        onChanged: (v) => setState(() => _force = v),
      ),
      const SizedBox(height: 12),
      FilledButton(onPressed: _save, child: Text(tr('Save'))),
    ]);
  }
}
