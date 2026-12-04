import 'package:flutter/material.dart';
import '../sync/sync_service.dart';

/// Home screen ke AppBar me lagao:  actions: [OnlineBadge()]
/// Online = hara, Offline = laal. Pending entries ka number bhi dikhata hai.
class OnlineBadge extends StatelessWidget {
  const OnlineBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final s = SyncService.instance;
    return ValueListenableBuilder<bool>(
      valueListenable: s.isOnline,
      builder: (_, online, __) => ValueListenableBuilder<int>(
        valueListenable: s.pending,
        builder: (_, pend, __) {
          final color = online ? Colors.green : Colors.red;
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: color.withOpacity(.12),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(online ? Icons.cloud_done : Icons.cloud_off, size: 16, color: color),
              const SizedBox(width: 4),
              Text(online ? 'Online' : 'Offline',
                  style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
              if (pend > 0) Text('  • $pend pending', style: const TextStyle(fontSize: 11)),
            ]),
          );
        },
      ),
    );
  }
}
