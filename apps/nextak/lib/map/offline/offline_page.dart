import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../basemap.dart';
import '../geo.dart';
import '../map_errors.dart';
import 'download_sheet.dart';
import 'offline_controller.dart';
import 'vector_offline.dart';

/// 離線地圖管理：下載目前畫面區域、進度、暫停續傳、刪除。
class OfflinePage extends StatefulWidget {
  const OfflinePage({
    super.key,
    required this.controller,
    required this.currentBounds,
    this.onSelectArea,
  });

  final OfflineController controller;

  /// 目前地圖畫面範圍；地圖尚未就緒時為 null。
  final Future<GeoBounds?> Function() currentBounds;

  /// 有值時「下載區域」回到地圖框選範圍（ROADMAP 1.37）：關閉本頁後呼叫。
  final VoidCallback? onSelectArea;

  @override
  State<OfflinePage> createState() => _OfflinePageState();
}

class _OfflinePageState extends State<OfflinePage> {
  Timer? _poll;

  OfflineController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    // MapLibre 續傳（含重開 App 後）沒有進度事件，頁面開著時定期更新。
    _poll = Timer.periodic(const Duration(seconds: 3), (_) {
      if (c.vectorRegions.any((r) => !r.complete && !r.paused)) {
        c.refreshVector();
      }
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _newDownload() async {
    if (widget.onSelectArea case final select?) {
      Navigator.of(context).pop();
      select();
      return;
    }
    final bounds = await widget.currentBounds();
    if (bounds == null || !mounted) return;
    await DownloadSheet.show(
      context,
      controller: c,
      basemap: c.store.selected,
      bounds: bounds,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.offlineMaps)),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-download'),
        onPressed: _newDownload,
        icon: const Icon(Icons.download),
        label: Text(t.downloadArea),
      ),
      body: ListenableBuilder(
        listenable: c,
        builder: (context, _) {
          final vectors = c.vectorRegions;
          final rasters = c.rasterDownloads;
          if (vectors.isEmpty && rasters.isEmpty) {
            return Center(child: Text(t.noOfflineMaps));
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 96),
            children: [
              if (vectors.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    t.offlineVectorHint(
                      Basemap.builtIns.map((b) => b.name).join('、'),
                    ),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              for (final r in vectors) _vectorTile(t, r),
              for (final b in rasters) _rasterTile(t, b),
            ],
          );
        },
      ),
    );
  }

  Widget _vectorTile(AppLocalizations t, VectorRegion r) {
    final percent = r.required == 0
        ? 0
        : (r.completed * 100 / r.required).floor().clamp(0, 100);
    final status = r.error != null
        ? mapErrorMessage(t, StateError(r.error!))
        : r.complete
        ? t.statusComplete
        : r.paused
        ? t.statusPaused
        : t.statusDownloading(percent);
    return _item(
      key: Key('vector-${r.id}'),
      title: r.name,
      lines: [
        '${t.zoomRange(r.minZoom, r.maxZoom)} · ${formatBytes(r.bytes)}',
        status,
      ],
      progress: r.complete ? null : percent / 100,
      actions: [
        if (!r.complete && r.error == null)
          r.paused
              ? IconButton(
                  tooltip: t.resume,
                  icon: const Icon(Icons.play_arrow),
                  onPressed: () => c.resumeVector(r),
                )
              : IconButton(
                  tooltip: t.pause,
                  icon: const Icon(Icons.pause),
                  onPressed: () => c.pauseVector(r),
                ),
        IconButton(
          tooltip: t.delete,
          icon: const Icon(Icons.delete_outline),
          onPressed: () => c.deleteVector(r),
        ),
      ],
    );
  }

  Widget _rasterTile(AppLocalizations t, Basemap b) {
    final d = b.download!;
    final percent = d.totalTiles == 0
        ? 100
        : (d.doneTiles * 100 / d.totalTiles).floor().clamp(0, 100);
    final running = c.raster.isRunning(b.id);
    final status = switch (d.state) {
      DownloadState.complete => t.statusComplete,
      DownloadState.failed => t.statusFailed,
      DownloadState.downloading when running => t.statusDownloading(percent),
      _ => t.statusPaused,
    };
    return _item(
      key: Key('raster-${b.id}'),
      title: b.name,
      lines: [
        t.statusTiles(d.doneTiles, d.totalTiles, formatBytes(d.bytes)),
        status,
        if (d.failedTiles > 0) t.statusFailedTiles(d.failedTiles),
      ],
      progress: d.state == DownloadState.complete ? null : percent / 100,
      actions: [
        if (running)
          IconButton(
            tooltip: t.pause,
            icon: const Icon(Icons.pause),
            onPressed: () => c.pauseRaster(b),
          )
        else if (d.state != DownloadState.complete || d.failedTiles > 0)
          IconButton(
            tooltip: t.resume,
            icon: const Icon(Icons.play_arrow),
            onPressed: () => c.resumeRaster(b),
          ),
        IconButton(
          tooltip: t.useAsBasemap,
          icon: const Icon(Icons.map_outlined),
          onPressed: () {
            c.store.select(b.id);
            Navigator.pop(context);
          },
        ),
        IconButton(
          tooltip: t.delete,
          icon: const Icon(Icons.delete_outline),
          onPressed: () => c.deleteRaster(b),
        ),
      ],
    );
  }

  Widget _item({
    required Key key,
    required String title,
    required List<String> lines,
    required double? progress,
    required List<Widget> actions,
  }) {
    return Card(
      key: key,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  for (final l in lines) Text(l),
                  if (progress != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: LinearProgressIndicator(value: progress),
                    ),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}
