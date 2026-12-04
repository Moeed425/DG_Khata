import 'local_db.dart';

/// Extra queries (dashboard, products). LocalDb me kuch badalna nahi parta.
extension LocalDbQueries on LocalDb {
  Future<List<Map<String, Object?>>> todayEntries(String uid) async {
    final d = await db;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).toUtc().toIso8601String();
    return d.rawQuery('''
      SELECT e.*, c.name AS customer_name
      FROM khata_entries e JOIN customers c ON c.id = e.customer_id
      WHERE e.user_id = ? AND e.is_deleted = 0 AND e.entry_date >= ?
      ORDER BY e.entry_date DESC''', [uid, start]);
  }

  Future<List<Map<String, Object?>>> products(String uid) async {
    final d = await db;
    return d.query('products',
        where: 'user_id = ? AND is_deleted = 0', whereArgs: [uid], orderBy: 'name COLLATE NOCASE');
  }

  Future<List<Map<String, Object?>>> lowStock(String uid) async {
    final d = await db;
    return d.query('products',
        where: 'user_id = ? AND is_deleted = 0 AND stock <= 5', whereArgs: [uid], orderBy: 'stock');
  }

  Future<int> customerCount(String uid) async {
    final d = await db;
    final r = await d.rawQuery(
        'SELECT COUNT(*) AS n FROM customers WHERE user_id = ? AND is_deleted = 0', [uid]);
    return (r.first['n'] as num).toInt();
  }

  Future<Map<String, Object?>?> customerById(String id) async {
    final d = await db;
    final r = await d.query('customers', where: 'id = ?', whereArgs: [id]);
    return r.isEmpty ? null : r.first;
  }
}
