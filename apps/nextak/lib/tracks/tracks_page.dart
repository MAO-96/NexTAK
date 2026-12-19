import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'track_controller.dart';

/// 儲存 GPX 檔；測試可換成假的。回傳是否已儲存。
typedef GpxSaver = Future<bool> Function(String fileName, String gpx);

Future<bool> saveGpxWithPicker(String fileName, String gpx) async {
  final uri = await FilePicker.saveFile(
    fileName: fileName,
    bytes: Uint8List.fromList(utf8.encode(gpx)),
    mimeType: 'application/gpx+xml',
  );
  return uri != null;
}

/// 移動軌跡（ROADMAP 1.7）：顯示開關、保留時間、各條軌跡的長度，匯出 GPX 或清除。
class TracksPage extends StatelessWidget {
  const TracksPage({
    super.key,
    required this.controller,
    this.saver = saveGpxWithPicker,
    this.selfName = '',
    this.onBacktrack,
  });

  /// 沿自己的軌跡返回（ROADMAP 1.38）；null 時不顯示。
  final ValueChanged<Track>? onBacktrack;

  final TrackController controller;
  final GpxSaver saver;

  /// 自己的呼號（匯出檔名與 GPX 名稱用）。
  final String selfName;

  String _name(AppLocalizations t, Track tr) => tr.uid == TrackController.selfId
      ? (selfName.isEmpty ? t.trackMine : selfName)
      : (tr.callsign.isEmpty ? tr.uid : tr.callsign);

  static String _retentionLabel(AppLocalizations t, Duration d) =>
      d.inHours >= 1
      ? t.durationHours(d.inHours)
      : t.durationMinutes(d.inMinutes);

  Future<void> _export(BuildContext context, Track tr) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final name = _name(t, tr);
    final start = DateTime.fromMillisecondsSinceEpoch(tr.points.first.atMs);
    final stamp =
        '${start.year}${_two(start.month)}${_two(start.day)}-'
        '${_two(start.hour)}${_two(start.minute)}';
    final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    try {
      final saved = await saver(
        'nextak-$safe-$stamp.gpx',
        trackToGpx(tr, name: name),
      );
      if (saved) {
        messenger.showSnackBar(SnackBar(content: Text(t.trackExported)));
      }
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(t.trackExportFailed)));
    }
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.tracks)),
      body: SafeArea(
        child: ListenableBuilder(
          listenable: controller,
          builder: (context, _) {
            final tracks = controller.tracks.toList()
              ..sort((a, b) {
                if (a.uid == TrackController.selfId) return -1;
                if (b.uid == TrackController.selfId) return 1;
                return _name(t, a).compareTo(_name(t, b));
              });
            return ListView(
              children: [
                SwitchListTile(
                  key: const Key('tracks-visible'),
                  title: Text(t.tracksShowOnMap),
                  value: controller.visible,
                  onChanged: (v) => unawaited(controller.setVisible(v)),
                ),
                ListTile(
                  title: Text(t.tracksRetention),
                  subtitle: Text(t.tracksRetentionHint),
                  trailing: DropdownButton<Duration>(
                    key: const Key('tracks-retention'),
                    value: controller.retention,
                    onChanged: (d) {
                      if (d != null) unawaited(controller.setRetention(d));
                    },
                    items: [
                      for (final d in TrackController.retentionChoices)
                        DropdownMenuItem(
                          value: d,
                          child: Text(_retentionLabel(t, d)),
                        ),
                    ],
                  ),
                ),
                const Divider(),
                if (tracks.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(t.tracksEmpty),
                  ),
                for (final tr in tracks)
                  ListTile(
                    key: Key('track-${tr.uid}'),
                    leading: Icon(
                      tr.uid == TrackController.selfId
                          ? Icons.person_pin_circle
                          : Icons.people_alt_outlined,
                    ),
                    title: Text(_name(t, tr)),
                    subtitle: Text(
                      t.trackSummary(
                        (tr.lengthM / 1000).toStringAsFixed(2),
                        tr.points.length,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if ((onBacktrack, tr.uid == TrackController.selfId)
                            case (final back?, true))
                          IconButton(
                            key: const Key('track-backtrack'),
                            icon: const Icon(Icons.u_turn_left),
                            tooltip: t.backtrack,
                            onPressed: () => back(tr),
                          ),
                        IconButton(
                          key: Key('track-export-${tr.uid}'),
                          icon: const Icon(Icons.file_download_outlined),
                          tooltip: t.trackExport,
                          onPressed: () => unawaited(_export(context, tr)),
                        ),
                        IconButton(
                          key: Key('track-clear-${tr.uid}'),
                          icon: const Icon(Icons.delete_outline),
                          tooltip: t.trackClear,
                          onPressed: () => unawaited(controller.clear(tr.uid)),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
