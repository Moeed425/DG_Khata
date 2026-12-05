import 'dart:math' as math;
import 'package:sqflite/sqflite.dart' show Sqflite;
import 'auth_service.dart';
import 'database/local_db.dart';

/// Cart ki ek line
class CartItem {
  final String? productId; // null = custom item (catalog me nahi)
  final String name;
  final double price;
  int qty;
  CartItem({this.productId, required this.name, required this.price, this.qty = 1});
  double get total => price * qty;
}

class PosService {
  /// Bill SQLite me ek hi transaction me save: bill + items + stock kam + (udhaar ho to khata entry)
  /// Sab offline chalta hai; net aane par sync ho jata hai.
  static Future<String> saveBill({
    required List<CartItem> items,
    required double discount,
    required String paymentType, // 'cash' | 'udhaar'
    String? customerId,
    String? customerName,
    String? note,
  }) async {
    final d = await LocalDb.instance.db;
    final uid = AuthService.uid;
    final billId = LocalDb.newId();
    final ts = LocalDb.now();
    final subtotal = items.fold<double>(0, (s, i) => s + i.total);
    final total = math.max(0.0, subtotal - discount);

    final count = Sqflite.firstIntValue(
            await d.rawQuery('SELECT COUNT(*) FROM bills WHERE user_id = ?', [uid])) ??
        0;
    final billNo = 'INV-${(count + 1).toString().padLeft(3, '0')}';

    await d.transaction((txn) async {
      await txn.insert('bills', {
        'id': billId,
        'user_id': uid,
        'bill_no': billNo,
        'customer_id': customerId,
        'customer_name': customerName,
        'subtotal': subtotal,
        'discount': discount,
        'total': total,
        'payment_type': paymentType,
        'note': note,
        'bill_date': ts,
        'is_deleted': 0,
        'created_at': ts,
        'updated_at': ts,
        'sync_status': 0,
      });

      for (final i in items) {
        await txn.insert('bill_items', {
          'id': LocalDb.newId(),
          'user_id': uid,
          'bill_id': billId,
          'product_id': i.productId,
          'name': i.name,
          'price': i.price,
          'qty': i.qty,
          'line_total': i.total,
          'is_deleted': 0,
          'created_at': ts,
          'updated_at': ts,
          'sync_status': 0,
        });
        if (i.productId != null) {
          // stock kam (0 se neeche nahi jata); product dobara sync hoga
          await txn.rawUpdate(
              'UPDATE products SET stock = MAX(stock - ?, 0), updated_at = ?, sync_status = 0 WHERE id = ?',
              [i.qty, ts, i.productId]);
        }
      }

      // Udhaar bill = customer ke khate me udhaar entry
      if (paymentType == 'udhaar' && customerId != null && total > 0) {
        await txn.insert('khata_entries', {
          'id': LocalDb.newId(),
          'user_id': uid,
          'customer_id': customerId,
          'type': 'udhaar',
          'amount': total,
          'note': 'Bill $billNo',
          'entry_date': ts,
          'is_deleted': 0,
          'created_at': ts,
          'updated_at': ts,
          'sync_status': 0,
        });
      }
    });
    return billId;
  }

  /// WhatsApp / text bill
  static String billText(String shop, Map<String, Object?> bill, List<Map<String, Object?>> items) {
    final b = StringBuffer('*$shop*\nBill #${bill['bill_no']}\n\n');
    for (final i in items) {
      b.writeln('${i['name']} x${i['qty']} = Rs. ${(i['line_total'] as num).round()}');
    }
    final disc = (bill['discount'] as num).toDouble();
    if (disc > 0) b.writeln('\nDiscount: Rs. ${disc.round()}');
    b.writeln('\n*Kul Bill: Rs. ${(bill['total'] as num).round()}*');
    b.writeln(bill['payment_type'] == 'udhaar' ? 'Udhaar (khate me likh diya gaya)' : 'Cash mila');
    b.write('\nShukriya!');
    return b.toString();
  }
}
