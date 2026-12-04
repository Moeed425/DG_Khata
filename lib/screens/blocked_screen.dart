import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/i18n.dart';

class BlockedScreen extends StatelessWidget {
  const BlockedScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.block, size: 72, color: Colors.red),
            const SizedBox(height: 16),
            const Text('Aap ka account block hai', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Admin se rabta karein.', textAlign: TextAlign.center),
            const SizedBox(height: 24),
            FilledButton(onPressed: () => AuthService.signOut(), child: Text(tr('Logout'))),
          ]),
        ),
      ),
    );
  }
}
