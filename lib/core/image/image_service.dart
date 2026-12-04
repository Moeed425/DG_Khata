import 'dart:io';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Compress ke baad bhi photo admin limit se bari ho to ye error aata hai
class ImageTooLargeException implements Exception {
  final int sizeKb;
  final int limitKb;
  ImageTooLargeException(this.sizeKb, this.limitKb);

  /// UI me dikhane ke liye message
  String get message =>
      'Photo bohat bari hai ($sizeKb KB). Limit $limitKb KB hai. Chhoti photo chunein.';
  @override
  String toString() => message;
}

class ImageService {
  static const bucket = 'dg-khata-images';

  /// Admin ki limit (Hive me cache hoti hai, offline me bhi milti hai)
  static int get maxKb =>
      (Hive.box('settings').get('max_image_size_kb', defaultValue: 300) as num).toInt();

  /// 1) Gallery/camera se photo chuno  2) compress  3) limit check
  /// Return: phone me saved compressed file. Limit paar ho to ImageTooLargeException.
  static Future<File?> pickAndPrepare({ImageSource source = ImageSource.gallery}) async {
    final picked = await ImagePicker().pickImage(source: source);
    if (picked == null) return null; // user ne cancel kiya
    return compressAndCheck(File(picked.path));
  }

  static Future<File> compressAndCheck(File original) async {
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'product_images'));
    await dir.create(recursive: true);
    final target = p.join(dir.path, '${DateTime.now().microsecondsSinceEpoch}.jpg');

    final result = await FlutterImageCompress.compressAndGetFile(
      original.path,
      target,
      minWidth: 800, // 800px se bari photo chhoti ho jayegi
      minHeight: 800,
      quality: 70,
      format: CompressFormat.jpeg,
    );
    if (result == null) throw Exception('Photo compress nahi ho saki');

    final file = File(result.path);
    final sizeKb = ((await file.length()) / 1024).ceil();
    final limit = maxKb;

    if (sizeKb > limit) {
      await file.delete(); // bari file phone me bhi na rakho
      throw ImageTooLargeException(sizeKb, limit);
    }
    return file; // sirf ye compressed file hi upload hogi
  }

  /// Supabase Storage me upload. Path: <user_id>/<product_id>.jpg
  /// Return: public URL
  static Future<String> upload(File file, String productId) async {
    // Double check: upload se pehle dobara size check (admin ne limit badli ho sakti hai)
    final sizeKb = ((await file.length()) / 1024).ceil();
    if (sizeKb > maxKb) throw ImageTooLargeException(sizeKb, maxKb);

    final client = Supabase.instance.client;
    final path = '${client.auth.currentUser!.id}/$productId.jpg';
    await client.storage.from(bucket).upload(
          path,
          file,
          fileOptions: const FileOptions(contentType: 'image/jpeg', upsert: true),
        );
    // ?v= taake photo badalne par purani cache na dikhe
    return '${client.storage.from(bucket).getPublicUrl(path)}?v=${DateTime.now().millisecondsSinceEpoch}';
  }
}
