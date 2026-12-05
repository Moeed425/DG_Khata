import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'util.dart';

/// PDF banata hai aur share/print sheet kholta hai (WhatsApp, Drive, Print...)
/// Note: PDF me Roman Urdu / English text. Urdu script ke liye alag font chahiye.
class PdfReport {
  static Future<void> allCustomers({
    required String shop,
    required List<Map<String, Object?>> customers,
  }) async {
    final doc = pw.Document();
    double total = 0;
    final rows = <List<String>>[];
    var i = 1;
    for (final c in customers) {
      final b = (c['balance'] as num).toDouble();
      total += b;
      rows.add(['${i++}', '${c['name']}', '${c['phone'] ?? ''}', money(b)]);
    }
    doc.addPage(pw.MultiPage(
      build: (_) => [
        pw.Header(level: 0, child: pw.Text('$shop - Khata Report', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold))),
        pw.Text('Date: ${fmtDate(DateTime.now().toIso8601String())}'),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(headers: ['#', 'Customer', 'Phone', 'Baaqi'], data: rows),
        pw.SizedBox(height: 12),
        pw.Text('Total Udhaar Lena: ${money(total)}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      ],
    ));
    await Printing.sharePdf(bytes: await doc.save(), filename: 'dg_khata_report.pdf');
  }

  static Future<void> customerStatement({
    required String shop,
    required Map<String, Object?> customer,
    required List<Map<String, Object?>> entries,
    required double balance,
  }) async {
    final doc = pw.Document();
    final rows = entries
        .map((e) => [
              fmtDate('${e['entry_date']}'),
              e['type'] == 'udhaar' ? 'Udhaar Diya' : 'Wapas Mila',
              '${e['note'] ?? ''}',
              money(e['amount'] as num),
            ])
        .toList();
    doc.addPage(pw.MultiPage(
      build: (_) => [
        pw.Header(level: 0, child: pw.Text('$shop - Hisab', style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold))),
        pw.Text('Customer: ${customer['name']}   Phone: ${customer['phone'] ?? ''}'),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(headers: ['Date', 'Type', 'Tafseel', 'Rs.'], data: rows),
        pw.SizedBox(height: 12),
        pw.Text('Kul Baaqi: ${money(balance)}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
      ],
    ));
    await Printing.sharePdf(bytes: await doc.save(), filename: 'hisab_${customer['name']}.pdf');
  }

  /// 80mm roll parchee (thermal printer / PDF share)
  static Future<void> receipt({
    required String shop,
    required Map<String, Object?> bill,
    required List<Map<String, Object?>> items,
  }) async {
    final doc = pw.Document();
    final discount = (bill['discount'] as num).toDouble();
    pw.Widget row(String a, String b, {bool bold = false}) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(child: pw.Text(a, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal))),
            pw.Text(b, style: pw.TextStyle(fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          ],
        );
    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.roll80,
      build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Center(child: pw.Text(shop, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold))),
        pw.Center(child: pw.Text('Bill #${bill['bill_no']}')),
        pw.Text(fmtDate('${bill['bill_date']}')),
        if ((bill['customer_name'] as String?)?.isNotEmpty == true) pw.Text('Customer: ${bill['customer_name']}'),
        pw.Divider(),
        ...items.map((i) => row('${i['name']} x${i['qty']}', money(i['line_total'] as num))),
        pw.Divider(),
        if (discount > 0) row('Subtotal', money(bill['subtotal'] as num)),
        if (discount > 0) row('Discount', '- ${money(discount)}'),
        row('KUL BILL', money(bill['total'] as num), bold: true),
        pw.SizedBox(height: 4),
        pw.Text(bill['payment_type'] == 'udhaar' ? 'Udhaar (khate me)' : 'Cash'),
        pw.SizedBox(height: 10),
        pw.Center(child: pw.Text('Shukriya!')),
      ]),
    ));
    await Printing.sharePdf(bytes: await doc.save(), filename: 'parchee_${bill['bill_no']}.pdf');
  }
}
