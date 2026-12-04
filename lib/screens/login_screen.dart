import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../core/util.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;

  Future<void> _login() async {
    setState(() => _busy = true);
    try {
      await AuthService.signInWithGoogle(); // browser khulega, wapas app me aayega
    } catch (e) {
      if (mounted) snack(context, 'Login nahi ho saka. Internet check karein.', error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 96, height: 96,
              decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(28)),
              child: const Icon(Icons.menu_book, color: Colors.white, size: 52),
            ),
            const SizedBox(height: 20),
            const Text('DG Khata', style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: AppColors.orange)),
            const SizedBox(height: 6),
            const Text('Dukaan ka digital hisab', style: TextStyle(fontSize: 16)),
            const SizedBox(height: 48),
            FilledButton.icon(
              onPressed: _busy ? null : _login,
              icon: const Icon(Icons.login),
              label: Text(tr('Sign in with Google')),
            ),
            const SizedBox(height: 16),
            const Text('Pehli baar login ke liye internet zaroori hai.\nUske baad app bina internet bhi chalti hai.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
          ]),
        ),
      ),
    );
  }
}
