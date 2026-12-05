import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../core/auth_service.dart';
import '../core/i18n.dart';
import '../core/theme.dart';

/// PIN (4 digit) + Fingerprint
class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const LockScreen({super.key, required this.onUnlocked});
  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    if (AuthService.fingerprintEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _fingerprint());
    }
  }

  Future<void> _fingerprint() async {
    try {
      final ok = await LocalAuthentication().authenticate(
        localizedReason: 'DG Khata kholne ke liye fingerprint lagayein',
        options: const AuthenticationOptions(biometricOnly: true),
      );
      if (ok) widget.onUnlocked();
    } catch (_) {}
  }

  void _check(String v) {
    if (v.length < 4) return;
    if (AuthService.checkPin(v)) {
      widget.onUnlocked();
    } else {
      setState(() => _error = 'Galat PIN');
      _ctrl.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Image.asset('assets/logo.png', width: 80, height: 80),
            ),
            const SizedBox(height: 16),
            Text(tr('Enter PIN'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            TextField(
              controller: _ctrl,
              autofocus: true,
              obscureText: true,
              maxLength: 4,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, letterSpacing: 16),
              decoration: InputDecoration(counterText: '', errorText: _error),
              onChanged: _check,
            ),
            if (AuthService.fingerprintEnabled) ...[
              const SizedBox(height: 24),
              IconButton(iconSize: 56, onPressed: _fingerprint, icon: const Icon(Icons.fingerprint, color: AppColors.green)),
            ],
          ]),
        ),
      ),
    );
  }
}
