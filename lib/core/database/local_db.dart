import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:uuid/uuid.dart';

/// Phone ki SQLite database. App ka SAARA data pehle yahan save hota hai.
/// sync_status: 0 = pending (upload baqi), 1 = synced
class LocalDb {
  LocalDb._();
  static final LocalDb instance = LocalDb._();
  static const _uuid = Uuid();

  Database? _db;
  Future<Database> get db async => _db ??= await _open();

  /// Sync me kaam aane wale column names (server ke columns jaisay hi)
  static const tableColumns = <String, List<String>>{
    'customers': ['id', 'user_id', 'name', 'phone', 'address', 'is_deleted', 'created_at', 'updated_at'],
    'products': ['id', 'user_id', 'name', 'price', 'stock', 'image_url', 'is_deleted', 'created_at', 'updated_at'],
    'khata_entries': ['id', 'user_id', 'customer_id', 'type', 'amount', 'note', 'entry_date', 'is_deleted', 'created_at', 'updated_at'],
    'bills': ['id', 'user_id', 'bill_no', 'customer_id', 'customer_name', 'subtotal', 'discount', 'total', 'payment_type', 'note', 'bill_date', 'is_deleted', 'created_at', 'updated_at'],
    'bill_items': ['id', 'user_id', 'bill_id', 'product_id', 'name', 'price', 'qty', 'line_total', 'is_deleted', 'created_at', 'updated_at'],
  };

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'dg_khata.db');
    return openDatabase(
      path,
      version: 2,
      onUpgrade: (d, oldV, newV) async {
        if (oldV < 2) await _createPosTables(d); // purane users ka data safe rehta hai
      },
      onConfigure: (d) => d.execute('PRAGMA foreign_keys = ON'),
      onCreate: (d, v) async {
        await d.execute('''
          CREATE TABLE customers (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            name TEXT NOT NULL,
            phone TEXT,
            address TEXT,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            sync_status INTEGER NOT NULL DEFAULT 0
          )''');
        await d.execute('''
          CREATE TABLE products (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            name TEXT NOT NULL,
            price REAL NOT NULL DEFAULT 0,
            stock INTEGER NOT NULL DEFAULT 0,
            image_url TEXT,
            image_local_path TEXT,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            sync_status INTEGER NOT NULL DEFAULT 0
          )''');
        await d.execute('''
          CREATE TABLE khata_entries (
            id TEXT PRIMARY KEY,
            user_id TEXT NOT NULL,
            customer_id TEXT NOT NULL,
            type TEXT NOT NULL CHECK (type IN ('udhaar','wapas')),
            amount REAL NOT NULL CHECK (amount > 0),
            note TEXT,
            entry_date TEXT NOT NULL,
            is_deleted INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL,
            sync_status INTEGER NOT NULL DEFAULT 0
          )''');
        await _createPosTables(d);
        // Sync ka "last pull" time yahan rakhte hain
        await d.execute('CREATE TABLE sync_meta (key TEXT PRIMARY KEY, value TEXT)');
        await d.execute('CREATE INDEX idx_c_sync ON customers(sync_status)');
        await d.execute('CREATE INDEX idx_p_sync ON products(sync_status)');
        await d.execute('CREATE INDEX idx_e_sync ON khata_entries(sync_status)');
        await d.execute('CREATE INDEX idx_e_cust ON khata_entries(customer_id)');
      },
    );
  }

  /// POS (Quick Bill) tables
  static Future<void> _createPosTables(Database d) async {
    await d.execute('''
      CREATE TABLE IF NOT EXISTS bills (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        bill_no TEXT NOT NULL,
        customer_id TEXT,
        customer_name TEXT,
        subtotal REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL DEFAULT 0,
        payment_type TEXT NOT NULL DEFAULT 'cash',
        note TEXT,
        bill_date TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status INTEGER NOT NULL DEFAULT 0
      )''');
    await d.execute('''
      CREATE TABLE IF NOT EXISTS bill_items (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        bill_id TEXT NOT NULL,
        product_id TEXT,
        name TEXT NOT NULL,
        price REAL NOT NULL DEFAULT 0,
        qty INTEGER NOT NULL DEFAULT 1,
        line_total REAL NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        sync_status INTEGER NOT NULL DEFAULT 0
      )''');
    await d.execute('CREATE INDEX IF NOT EXISTS idx_b_sync ON bills(sync_status)');
    await d.execute('CREATE INDEX IF NOT EXISTS idx_bi_sync ON bill_items(sync_status)');
    await d.execute('CREATE INDEX IF NOT EXISTS idx_bi_bill ON bill_items(bill_id)');
  }

  static String now() => DateTime.now().toUtc().toIso8601String();
  static String newId() => _uuid.v4();

  // ---------- Generic helpers (har insert/update pending ban jata hai) ----------

  Future<String> insert(String table, Map<String, Object?> data) async {
    final d = await db;
    final id = (data['id'] as String?) ?? newId();
    final ts = now();
    await d.insert(table, {
      ...data,
      'id': id,
      'created_at': ts,
      'updated_at': ts,
      'sync_status': 0, // PENDING
    });
    return id;
  }

  Future<void> update(String table, String id, Map<String, Object?> data) async {
    final d = await db;
    await d.update(table, {...data, 'updated_at': now(), 'sync_status': 0},
        where: 'id = ?', whereArgs: [id]);
  }

  /// Delete = soft delete (is_deleted=1) taake server par bhi delete sync ho
  Future<void> softDelete(String table, String id) =>
      update(table, id, {'is_deleted': 1});

  // ---------- Khata queries ----------

  /// Customer list + har customer ka balance (udhaar - wapas)
  Future<List<Map<String, Object?>>> customersWithBalance(String userId) async {
    final d = await db;
    return d.rawQuery('''
      SELECT c.*,
        COALESCE(SUM(CASE WHEN e.type='udhaar' THEN e.amount
                          WHEN e.type='wapas'  THEN -e.amount END), 0) AS balance
      FROM customers c
      LEFT JOIN khata_entries e
        ON e.customer_id = c.id AND e.is_deleted = 0
      WHERE c.is_deleted = 0 AND c.user_id = ?
      GROUP BY c.id
      ORDER BY c.name COLLATE NOCASE''', [userId]);
  }

  /// Ek customer ka balance
  Future<double> customerBalance(String customerId) async {
    final d = await db;
    final r = await d.rawQuery('''
      SELECT COALESCE(SUM(CASE WHEN type='udhaar' THEN amount ELSE -amount END),0) AS b
      FROM khata_entries WHERE customer_id = ? AND is_deleted = 0''', [customerId]);
    return (r.first['b'] as num).toDouble();
  }

  Future<List<Map<String, Object?>>> entriesOf(String customerId) async {
    final d = await db;
    return d.query('khata_entries',
        where: 'customer_id = ? AND is_deleted = 0',
        whereArgs: [customerId],
        orderBy: 'entry_date DESC');
  }

  /// Total kitna udhaar bahar hai (dashboard ke liye)
  Future<double> totalOutstanding(String userId) async {
    final d = await db;
    final r = await d.rawQuery('''
      SELECT COALESCE(SUM(CASE WHEN type='udhaar' THEN amount ELSE -amount END),0) AS b
      FROM khata_entries WHERE user_id = ? AND is_deleted = 0''', [userId]);
    return (r.first['b'] as num).toDouble();
  }

  Future<int> pendingCount() async {
    final d = await db;
    var total = 0;
    for (final t in tableColumns.keys) {
      total += Sqflite.firstIntValue(
              await d.rawQuery('SELECT COUNT(*) FROM $t WHERE sync_status = 0')) ??
          0;
    }
    return total;
  }

  // ---------- sync_meta ----------
  Future<String?> getMeta(String key) async {
    final d = await db;
    final r = await d.query('sync_meta', where: 'key = ?', whereArgs: [key]);
    return r.isEmpty ? null : r.first['value'] as String;
  }

  Future<void> setMeta(String key, String value) async {
    final d = await db;
    await d.insert('sync_meta', {'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Logout par local data saaf (doosra user login kare to purana data na dikhe)
  Future<void> clearAll() async {
    final d = await db;
    for (final t in [...tableColumns.keys, 'sync_meta']) {
      await d.delete(t);
    }
  }
}
