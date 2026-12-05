import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// English / Urdu. Screens me tr('Text') likho; Urdu on ho to neeche ka translation aata hai.
final ValueNotifier<String> appLang = ValueNotifier('en');

void loadLang() => appLang.value = Hive.box('settings').get('lang', defaultValue: 'en') as String;

Future<void> setLang(String code) async {
  await Hive.box('settings').put('lang', code);
  appLang.value = code;
}

String tr(String key) => appLang.value == 'ur' ? (_ur[key] ?? key) : key;

const _ur = <String, String>{
  'Home': 'ہوم',
  'Customer': 'کسٹمر',
  'Customers': 'کسٹمرز',
  'Product': 'پروڈکٹ',
  'Products': 'پروڈکٹس',
  'Khata': 'کھاتہ',
  'Report': 'رپورٹ',
  'Settings': 'سیٹنگز',
  'Total Udhaar Lena': 'کل ادھار لینا',
  'Aap ne lena hai': 'آپ نے لینا ہے',
  'Total Customers': 'کل کسٹمرز',
  'Nayi Entry': 'نئی انٹری',
  'Product Add': 'پروڈکٹ شامل کریں',
  'Report Dekhein': 'رپورٹ دیکھیں',
  'Aaj ki Entry (Today)': 'آج کی انٹری',
  'Low Stock Alert': 'سٹاک کم ہے',
  'Udhaar Do': 'ادھار دو',
  'Wapas Lo': 'واپس لو',
  'Hisab History': 'حساب ہسٹری',
  'Kul Baaqi': 'کل باقی',
  'WhatsApp Reminder Bhejein': 'واٹس ایپ ریمائنڈر بھیجیں',
  'Save': 'محفوظ کریں',
  'Cancel': 'منسوخ',
  'Delete': 'حذف کریں',
  'Edit': 'ایڈٹ',
  'Name': 'نام',
  'Phone': 'فون',
  'Address': 'پتہ',
  'Amount': 'رقم',
  'Note': 'تفصیل',
  'Price': 'قیمت',
  'Stock': 'سٹاک',
  'Search': 'تلاش',
  'Language': 'زبان',
  'Logout': 'لاگ آؤٹ',
  'PIN Lock': 'پن لاک',
  'Fingerprint Lock': 'فنگر پرنٹ لاک',
  'Admin Panel': 'ایڈمن پینل',
  'Sign in with Google': 'گوگل سے لاگ ان کریں',
  'Online': 'آن لائن',
  'Offline': 'آف لائن',
  'PDF Report': 'پی ڈی ایف رپورٹ',
  'Add Customer': 'کسٹمر شامل کریں',
  'Add Product': 'پروڈکٹ شامل کریں',
  'Enter PIN': 'پن درج کریں',
  'Check Update': 'اپڈیٹ چیک کریں',
  'Quick Bill (POS)': 'کوئیک بل (پی او ایس)',
  'Quick Bill': 'کوئیک بل',
  'Bills': 'بلز',
  'Aaj ki Sale': 'آج کی سیل',
  'Print Parchee': 'پرچی پرنٹ کریں',
  'WhatsApp Bill': 'واٹس ایپ بل',
  'Cash': 'کیش',
  'Udhaar': 'ادھار',
  'Kul Bill': 'کل بل',
};
