import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../core/auth_service.dart';
import '../core/database/local_db.dart';
import '../core/database/local_db_queries.dart';
import '../core/i18n.dart';
import '../core/sync/sync_service.dart';
import '../core/theme.dart';
import '../core/util.dart';
import 'product_form_screen.dart';

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final _search = TextEditingController();
  String _q = '';
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.orange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: Text(tr('Add Product')),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const ProductFormScreen()));
          setState(() {});
        },
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
          child: TextField(
            controller: _search,
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.search),
              hintText: '${tr('Search')} (${tr('Product')})',
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _search.clear();
                        _q = '';
                      }),
                    ),
            ),
            onChanged: (v) => setState(() => _q = v.trim().toLowerCase()),
          ),
        ),
        Expanded(
          child: ValueListenableBuilder<int>(
        valueListenable: SyncService.instance.dataVersion,
        builder: (_, __, ___) => FutureBuilder<List<Map<String, Object?>>>(
          future: LocalDb.instance.products(AuthService.uid),
          builder: (context, snap) {
            if (!snap.hasData) return const Center(child: CircularProgressIndicator());
            final list = snap.data!.where((p) => '${p['name']}'.toLowerCase().contains(_q)).toList();
            if (list.isEmpty) return Center(child: Text(_q.isEmpty ? 'Koi product nahi' : 'Is naam ka koi product nahi mila'));
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final p = list[i];
                final low = (p['stock'] as num) <= 5;
                return Card(
                  child: ListTile(
                    leading: ProductImage(product: p, size: 52),
                    title: Text('${p['name']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text('${money(p['price'] as num)}  •  ${tr('Stock')}: ${p['stock']}',
                        style: TextStyle(color: low ? Colors.red : null)),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        await LocalDb.instance.softDelete('products', '${p['id']}');
                        await SyncService.instance.afterLocalWrite();
                        setState(() {});
                      },
                    ),
                    onTap: () async {
                      await Navigator.push(
                          context, MaterialPageRoute(builder: (_) => ProductFormScreen(product: p)));
                      setState(() {});
                    },
                  ),
                );
              },
            );
          },
        ),
      )),
      ]),
    );
  }
}

/// Pehle phone ki local photo, warna net wali (cache ke sath)
class ProductImage extends StatelessWidget {
  final Map<String, Object?> product;
  final double size;
  const ProductImage({super.key, required this.product, this.size = 52});

  @override
  Widget build(BuildContext context) {
    final local = product['image_local_path'] as String?;
    final url = product['image_url'] as String?;
    Widget child;
    if (local != null && local.isNotEmpty && File(local).existsSync()) {
      child = Image.file(File(local), width: size, height: size, fit: BoxFit.cover);
    } else if (url != null && url.isNotEmpty) {
      child = CachedNetworkImage(
        imageUrl: url, width: size, height: size, fit: BoxFit.cover,
        errorWidget: (_, __, ___) => const Icon(Icons.inventory_2),
      );
    } else {
      child = Container(width: size, height: size, color: const Color(0xFFFFDBCF), child: const Icon(Icons.inventory_2));
    }
    return ClipRRect(borderRadius: BorderRadius.circular(10), child: child);
  }
}
