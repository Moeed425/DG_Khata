import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../core/auth_service.dart';
import '../core/i18n.dart';
import '../core/update/update_service.dart';
import '../core/util.dart';
import 'admin_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _version = '';

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((i) => setState(() => _version = i.version));
  }

  Future<void> _setPin() async {
    final a = TextEditingController(), b = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(tr('PIN Lock')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: a, obscureText: true, maxLength: 4, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Naya PIN (4 digit)')),
          TextField(controller: b, obscureText: true, maxLength: 4, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'PIN dobara')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text(tr('Save'))),
        ],
      ),
    );
    if (ok != true) return;
    if (a.text.length != 4 || a.text != b.text) {
      if (mounted) snack(context, 'PIN 4 digit ka ho aur dono baar same ho', error: true);
      return;
    }
    await AuthService.setPin(a.text);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tr('Settings'))),
      body: ListView(children: [
        ListTile(
          leading: const Icon(Icons.person),
          title: Text(AuthService.user?.email ?? ''),
          subtitle: Text(AuthService.isAdmin ? 'Admin' : 'Shopkeeper'),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.language),
          title: Text(tr('Language')),
          trailing: SegmentedButton<String>(
            segments: const [ButtonSegment(value: 'en', label: Text('English')), ButtonSegment(value: 'ur', label: Text('اردو'))],
            selected: {appLang.value},
            onSelectionChanged: (s) async {
              await setLang(s.first);
              if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
            },
          ),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.lock),
          title: Text(tr('PIN Lock')),
          value: AuthService.pinEnabled,
          onChanged: (v) async {
            if (v) {
              await _setPin();
            } else {
              await AuthService.removePin();
              setState(() {});
            }
          },
        ),
        if (AuthService.pinEnabled)
          SwitchListTile(
            secondary: const Icon(Icons.fingerprint),
            title: Text(tr('Fingerprint Lock')),
            value: AuthService.fingerprintEnabled,
            onChanged: (v) async {
              if (v) {
                final auth = LocalAuthentication();
                final can = await auth.canCheckBiometrics || await auth.isDeviceSupported();
                if (!can) {
                  if (mounted) snack(context, 'Is phone me fingerprint available nahi', error: true);
                  return;
                }
                final ok = await auth.authenticate(
                    localizedReason: 'Fingerprint lock on karne ke liye',
                    options: const AuthenticationOptions(biometricOnly: true));
                if (!ok) return;
              }
              await AuthService.setFingerprint(v);
              setState(() {});
            },
          ),
        if (AuthService.isAdmin)
          ListTile(
            leading: const Icon(Icons.admin_panel_settings),
            title: Text(tr('Admin Panel')),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminScreen())),
          ),
        ListTile(
          leading: const Icon(Icons.system_update),
          title: Text(tr('Check Update')),
          subtitle: Text('Version $_version'),
          onTap: () async {
            final info = await UpdateService.check();
            if (!context.mounted) return;
            if (info == null) {
              final why = await UpdateService.diagnose();
              if (!context.mounted) return;
              showDialog(
                context: context,
                builder: (_) => AlertDialog(
                  title: Text(tr('Check Update')),
                  content: Text(why),
                  actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
                ),
              );
            } else {
              UpdateService.checkAndPrompt(context);
            }
          },
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.logout, color: Colors.red),
          title: Text(tr('Logout'), style: const TextStyle(color: Colors.red)),
          onTap: () async {
            final err = await AuthService.signOut();
            if (err != null && context.mounted) snack(context, err, error: true);
            if (err == null && context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
          },
        ),
      ]),
    );
  }
}
