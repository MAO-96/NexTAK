import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// 標記選單裡的照片縮圖（點一下看大圖）。
class MarkerPhotoThumb extends StatelessWidget {
  const MarkerPhotoThumb({super.key, required this.path, required this.onTap});

  final String path;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    child: InkWell(
      key: const Key('marker-photo-thumb'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Image.file(
          File(path),
          height: 140,
          width: double.infinity,
          fit: BoxFit.cover,
          // 只解碼縮圖大小，避免大照片吃記憶體。
          cacheHeight: 420,
          errorBuilder: (_, _, _) => const SizedBox(
            height: 48,
            child: Center(child: Icon(Icons.broken_image_outlined)),
          ),
        ),
      ),
    ),
  );
}

/// 全螢幕看標記照片，可縮放，可移除照片。
class MarkerPhotoPage extends StatelessWidget {
  const MarkerPhotoPage({
    super.key,
    required this.title,
    required this.path,
    required this.onRemove,
  });

  final String title;
  final String path;
  final Future<void> Function() onRemove;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            key: const Key('marker-photo-remove'),
            tooltip: t.markerPhotoRemove,
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  content: Text(t.markerPhotoRemoveConfirm),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: Text(t.cancel),
                    ),
                    FilledButton(
                      key: const Key('marker-photo-remove-confirm'),
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(t.delete),
                    ),
                  ],
                ),
              );
              if (ok != true) return;
              await onRemove();
              if (context.mounted) Navigator.pop(context);
            },
          ),
        ],
      ),
      body: InteractiveViewer(
        maxScale: 8,
        child: Center(
          child: Image.file(
            File(path),
            errorBuilder: (_, _, _) => const Icon(
              Icons.broken_image_outlined,
              color: Colors.white54,
              size: 64,
            ),
          ),
        ),
      ),
    );
  }
}
