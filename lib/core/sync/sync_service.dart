import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../database/local_db.dart';
import '../image/image_service.dart';

/// OFFLINE-FIRST SYNC
///   App hamesha SQLite se padhti/likhti hai.
///   Net aate hi: PUSH (pending -> Supabase) phir PULL (Supabase -> phone)
class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  static const _tables = ['customers', 'products', 'khata_entries', 'bills', 'bill_items']; // order zaroori hai

  final _db = LocalDb.instance;

  /// Phone ki local table -> Supabase ki dg_khata_ table
  static const _remote = {
    'customers': 'dg_khata_customers',
    'products': 'dg_khata_products',
    'khata_entries': 'dg_khata_transactions',
    'bills': 'dg_khata_bills',
    'bill_items': 'dg_khata_bill_items',
  };
  SupabaseClient get _sb => Supabase.instance.client;

  /// Home screen ka Online/Offline indicator isay sunta hai
  final ValueNotifier<bool> isOnline = ValueNotifier(false);
  /// Sync chal raha hai? (spinner ke liye)
  final ValueNotifier<bool> isSyncing = ValueNotifier(false);
  /// Kitni entries upload baqi hain
  final ValueNotifier<int> pending = ValueNotifier(0);
  /// Sync ke baad badalta hai: screens isay sun kar data dobara load karti hain
  final ValueNotifier<int> dataVersion = ValueNotifier(0);

  StreamSubscription? _sub;
  bool _running = false;

  /// App start par ek baar call karo
  Future<void> start() async {
    isOnline.value = await _checkOnline();
    pending.value = await _db.pendingCount();

    // Net on/off hone par khud sync
    _sub = Connectivity().onConnectivityChanged.listen((_) async {
      final online = await _checkOnline();
      isOnline.value = online;
      if (online) unawaited(syncNow());
    });
  }

  void dispose() => _sub?.cancel();

  /// Wifi/data on hona kaafi nahi, asal internet check karte hain
  Future<bool> _checkOnline() async {
    final c = await Connectivity().checkConnectivity();
    if (c.every((r) => r == ConnectivityResult.none)) return false;
    try {
      final r = await InternetAddress.lookup('supabase.com').timeout(const Duration(seconds: 4));
      return r.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Entry/customer save karne ke baad call karo: pending count update + (online ho to) sync
  Future<void> afterLocalWrite() async {
    pending.value = await _db.pendingCount();
    dataVersion.value++;
    if (isOnline.value) unawaited(syncNow());
  }

  /// Poora sync. Return true = kamyab
  Future<bool> syncNow() async {
    if (_running) return false;           // ek waqt me sirf ek sync
    if (_sb.auth.currentUser == null) return false;
    if (!await _checkOnline()) {
      isOnline.value = false;
      return false;
    }
    isOnline.value = true;
    _running = true;
    isSyncing.value = true;
    try {
      await _pullSettings();
      for (final t in _tables) { await _push(t); }
      for (final t in _tables) { await _pull(t); }
      dataVersion.value++;
      return true;
    } catch (e) {
      debugPrint('Sync error: $e'); // pending rows pending hi rehti hain, agli baar retry
      return false;
    } finally {
      _running = false;
      isSyncing.value = false;
      pending.value = await _db.pendingCount();
    }
  }

  // ---------------- PUSH: phone -> Supabase ----------------
  Future<void> _push(String table) async {
    final d = await _db.db;
    final cols = LocalDb.tableColumns[table]!;

    while (true) {
      final rows = await d.query(table, where: 'sync_status = 0', limit: 100);
      if (rows.isEmpty) break;

      final payload = <Map<String, Object?>>[];
      for (final r in rows) {
        final row = <String, Object?>{for (final c in cols) c: r[c]};

        // Offline li hui product photo ab upload karo
        if (table == 'products') {
          final local = r['image_local_path'] as String?;
          if (local != null && local.isNotEmpty && File(local).existsSync()) {
            row['image_url'] = await ImageService.upload(File(local), r['id'] as String);
          }
        }
        row['is_deleted'] = (r['is_deleted'] == 1); // SQLite int -> Postgres bool
        row['owner_id'] = row.remove('user_id');     // server par column ka naam owner_id hai
        row['app_name'] = 'dg_khata';
        payload.add(row);
      }

      await _sb.from(_remote[table]!).upsert(payload, onConflict: 'id');

      // Upload kamyab -> synced mark karo
      // (sirf wohi rows jin ka updated_at wahi hai jo bheja tha; beech me edit hui to pending rahegi)
      final batch = d.batch();
      for (final r in rows) {
        final upd = <String, Object?>{'sync_status': 1};
        if (table == 'products' && (r['image_local_path'] as String?)?.isNotEmpty == true) {
          upd['image_url'] = payload.firstWhere((x) => x['id'] == r['id'])['image_url'];
          upd['image_local_path'] = null;
        }
        batch.update(table, upd,
            where: 'id = ? AND updated_at = ?', whereArgs: [r['id'], r['updated_at']]);
      }
      await batch.commit(noResult: true);
      if (rows.length < 100) break;
    }
  }

  // ---------------- PULL: Supabase -> phone ----------------
  Future<void> _pull(String table) async {
    final d = await _db.db;
    final cols = LocalDb.tableColumns[table]!;
    final metaKey = 'last_pull_$table';
    var since = await _db.getMeta(metaKey) ?? '1970-01-01T00:00:00Z';
    final uid = _sb.auth.currentUser!.id;

    while (true) {
      final remote = await _sb
          .from(_remote[table]!)
          .select()
          .eq('owner_id', uid)
          .gt('server_updated_at', since)
          .order('server_updated_at', ascending: true)
          .limit(500);
      if (remote.isEmpty) break;

      for (final r in remote) {
        // Phone par isi row me pending change ho to server wala overwrite NA kare
        final local = await d.query(table,
            columns: ['sync_status'], where: 'id = ?', whereArgs: [r['id']]);
        if (local.isNotEmpty && local.first['sync_status'] == 0) continue;

        final row = <String, Object?>{
          for (final c in cols) c: (c == 'user_id' ? r['owner_id'] : r[c]),
          'is_deleted': (r['is_deleted'] == true) ? 1 : 0,
          'sync_status': 1,
        };
        await d.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
      }

      since = remote.last['server_updated_at'] as String;
      await _db.setMeta(metaKey, since);
      if (remote.length < 500) break;
    }
  }

  // ---------------- Admin settings -> Hive cache ----------------
  Future<void> _pullSettings() async {
    final rows = await _sb.from('dg_khata_app_settings').select().eq('app_name', 'dg_khata');
    final box = Hive.box('settings');
    for (final r in rows) {
      final key = r['key'] as String;
      final value = r['value'] as String;
      box.put(key, key == 'max_image_size_kb' ? (int.tryParse(value) ?? 300) : value);
    }
  }
}
