import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/i18n.dart';
import '../core/image/image_service.dart';
import '../core/sync/sync_service.dart';
import '../core/util.dart';
import 'products_screen.dart' show ProductImage;

/// Product Add / Edit. Photo: compress -> admin limit check -> phone me save -> net par upload
class ProductFormScreen extends StatefulWidget {
  final Map<String, Object?>? product;
  const ProductFormScreen({super.key, this.product});
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  late final _name = TextEditingController(text: '${widget.product?['name'] ?? ''}');
  late final _price = TextEditingController(text: widget.product == null ? '' : '${widget.product!['price']}');
  late final _stock = TextEditingController(text: widget.product == null ? '' : '${widget.product!['stock']}');
  File? _newImage;
  bool _busy = false;

  Future<void> _pick(ImageSource src) async {
    setState(() => _busy = true);
    try {
      final f = await ImageService.pickAndPrepare(source: src);
      if (f != null) setState(() => _newImage = f);
    } on ImageTooLargeException catch (e) {
      if (mounted) snack(context, e.message, error: true); // upload ROK diya
    } catch (e) {
      if (mounted) snack(context, 'Photo load nahi ho saki', error: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _save() async {
    final price = double.tryParse(_price.text.trim());
    final stock = int.tryParse(_stock.text.trim()) ?? 0;
    if (_name.text.trim().isEmpty || price == null) {
      return snack(context, 'Naam aur qeemat likhein', error: true);
    }
    final data = <String, Object?>{
      'user_id': AuthService.uid,
      'name': _name.text.trim(),
      'price': price,
      'stock': stock,
    };
    if (_newImage != null) data['image_local_path'] = _newImage!.path;
    final db = LocalDb.instance;
    if (widget.product == null) {
      await db.insert('products', data);
    } else {
      await db.update('products', '${widget.product!['id']}', data);
    }
    await SyncService.instance.afterLocalWrite();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final preview = _newImage != null
        ? ClipRRect(borderRadius: BorderRadius.circular(14), child: Image.file(_newImage!, height: 140, fit: BoxFit.cover))
        : (widget.product != null ? ProductImage(product: widget.product!, size: 140) : const Icon(Icons.add_a_photo, size: 60));
    return Scaffold(
      appBar: AppBar(title: Text(widget.product == null ? tr('Add Product') : tr('Edit'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Center(child: preview),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => _pick(ImageSource.camera), icon: const Icon(Icons.camera_alt), label: const Text('Camera'))),
          const SizedBox(width: 12),
          Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : () => _pick(ImageSource.gallery), icon: const Icon(Icons.photo), label: const Text('Gallery'))),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Text('Photo ki limit: ${ImageService.maxKb} KB (admin ne tay ki)', style: const TextStyle(fontSize: 12)),
        ),
        const SizedBox(height: 8),
        TextField(controller: _name, decoration: InputDecoration(labelText: tr('Name'))),
        const SizedBox(height: 12),
        TextField(controller: _price, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: '${tr('Price')} (Rs.)')),
        const SizedBox(height: 12),
        TextField(controller: _stock, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: tr('Stock'))),
        const SizedBox(height: 24),
        FilledButton(onPressed: _busy ? null : _save, child: Text(tr('Save'))),
      ]),
    );
  }
}
