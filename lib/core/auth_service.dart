import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';
import 'database/local_db.dart';
import 'sync/sync_service.dart';

/// Google login + profile (role / blocked) + PIN
class AuthService {
  static SupabaseClient get _sb => Supabase.instance.client;
  static Box get _box => Hive.box('settings');

  static User? get user => _sb.auth.currentUser;
  static String get uid => user!.id;

  static bool get isAdmin => _box.get('role', defaultValue: 'shopkeeper') == 'admin';
  static bool get isBlocked => _box.get('is_blocked', defaultValue: false) == true;
  static String get shopName {
    final n = (_box.get('shop_name') as String?)?.trim() ?? '';
    return n.isEmpty ? 'DG Khata' : n;
  }

  /// Browser me Google login khulta hai, phir app wapas khulti hai
  static Future<void> signInWithGoogle() async {
    await _sb.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: AppConfig.redirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  /// Login ke foran baad: agar doosra user hai to purana local data saaf
  static Future<void> afterLogin() async {
    if (user == null) return;
    if (_box.get('last_user_id') != user!.id) {
      await LocalDb.instance.clearAll();
      await _box.put('last_user_id', user!.id);
      await _box.delete('pin_hash');
      await _box.put('fingerprint', false);
    }
    await refreshProfile();
  }

  /// users table se role + block status (online ho to). Offline me purani cache chalti hai.
  static Future<void> refreshProfile() async {
    if (user == null) return;
    try {
      await _sb.rpc('dg_khata_register_me'); // profile banata hai (admin Gmail ko admin)
      final row = await _sb.from('dg_khata_users').select().eq('owner_id', user!.id).maybeSingle();
      if (row != null) {
        await _box.put('role', row['role']);
        await _box.put('is_blocked', row['is_blocked'] == true);
        final name = (row['shop_name'] as String?) ??
            (user!.userMetadata?['full_name'] as String?) ??
            '';
        await _box.put('shop_name', name);
      }
    } catch (_) {}
  }

  /// Logout: pending entries ho to pehle sync, warna data zaya ho jata
  /// Return: null = logout ho gaya, warna error message
  static Future<String?> signOut() async {
    if (await LocalDb.instance.pendingCount() > 0) {
      await SyncService.instance.syncNow();
      final left = await LocalDb.instance.pendingCount();
      if (left > 0) {
        return '$left entries abhi upload nahi hui. Internet on karke dobara try karein.';
      }
    }
    await LocalDb.instance.clearAll();
    await _box.delete('last_user_id');
    await _box.delete('role');
    await _box.delete('is_blocked');
    await _sb.auth.signOut();
    return null;
  }

  // ---------------- PIN ----------------
  static String _hash(String pin) => sha256.convert(utf8.encode('dg_khata:$pin')).toString();
  static bool get pinEnabled => _box.get('pin_hash') != null;
  static bool get fingerprintEnabled => _box.get('fingerprint', defaultValue: false) == true;
  static Future<void> setPin(String pin) => _box.put('pin_hash', _hash(pin));
  static Future<void> removePin() async {
    await _box.delete('pin_hash');
    await _box.put('fingerprint', false);
  }
  static bool checkPin(String pin) => _box.get('pin_hash') == _hash(pin);
  static Future<void> setFingerprint(bool v) => _box.put('fingerprint', v);
}
