import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'basemap.dart';
import 'basemap_store.dart';
import 'map_errors.dart';

/// 底圖選擇：列出內建、匯入、離線下載的底圖，可匯入 ATAK 地圖來源與圖資包。
class BasemapSheet extends StatelessWidget {
  const BasemapSheet({
    super.key,
    required this.store,
    this.scanner = _cameraScan,
    this.qrView = _barcodeView,
  });

  final BasemapStore store;

  /// 掃描 QR code；測試時可換掉。
  final Future<String?> Function(BuildContext context) scanner;

  /// 顯示 QR code；測試時可換掉（原生元件在主機測試無法繪製）。
  final Widget Function(String data) qrView;

  static Future<String?> _cameraScan(BuildContext context) async =>
      (await scanBarcode(context, formats: {BarcodeFormat.qrCode}))?.text;

  static Widget _barcodeView(String data) => Container(
    color: Colors.white,
    padding: const EdgeInsets.all(8),
    child: BarcodeView(data, width: 280, height: 280),
  );

  /// QR code 能放的文字上限（位元組，留一些餘裕）。
  static const maxQrBytes = 2000;

  static Future<void> show(BuildContext context, BasemapStore store) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => BasemapSheet(store: store),
      );

  Future<void> _importText(BuildContext context, String text) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final n = (await store.importText(text)).length;
      messenger.showSnackBar(SnackBar(content: Text(t.importDone(n))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(mapErrorMessage(t, e))));
    }
  }

  /// 貼上網址或 XML 內容。
  Future<void> _importPasted(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.importMapText),
        content: TextField(
          key: const Key('import-map-text-field'),
          controller: ctrl,
          autofocus: true,
          minLines: 1,
          maxLines: 6,
          decoration: InputDecoration(hintText: t.importMapTextHint),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t.cancel)),
          FilledButton(
            key: const Key('import-map-text-ok'),
            onPressed: () => Navigator.pop(c, ctrl.text),
            child: Text(t.importMap),
          ),
        ],
      ),
    );
    if (text == null || text.trim().isEmpty || !context.mounted) return;
    await _importText(context, text);
  }

  Future<void> _importQr(BuildContext context) async {
    final text = await scanner(context);
    if (text == null || !context.mounted) return;
    await _importText(context, text);
  }

  /// 分享匯入的地圖來源：QR code 給隊友掃，或複製 XML。
  Future<void> _share(BuildContext context, Basemap b) async {
    final t = AppLocalizations.of(context);
    final xml = b.sourceXml!;
    final fits = utf8.encode(xml).length <= maxQrBytes;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(b.name),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (fits) ...[
              Center(key: const Key('map-source-qr'), child: qrView(xml)),
              const SizedBox(height: 8),
              Text(t.shareMapSourceHint),
            ] else
              Text(t.shareMapSourceTooLong),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('map-source-copy'),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: xml));
              if (c.mounted) Navigator.pop(c);
            },
            child: Text(t.copyXml),
          ),
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t.close)),
        ],
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // Android 的檔案選擇器不認得 .mbtiles 等副檔名的 MIME，改用 any 再由檔名判斷。
    final picked = await FilePicker.pickFiles(type: FileType.any);
    var count = 0;
    for (final f in picked) {
      File? temp;
      try {
        var path = f.path;
        if (path == null) {
          // 檔案不在本機路徑（Android content:// 等）：先串流複製到暫存檔。
          final dir = await Directory('${store.rootDir.path}/import-tmp')
              .create(recursive: true);
          temp = File('${dir.path}/${f.name}');
          final sink = temp.openWrite();
          await sink.addStream(f.readAsByteStream());
          await sink.close();
          path = temp.path;
        }
        count += (await store.importFile(path, displayName: f.name)).length;
      } catch (e) {
        messenger.showSnackBar(
          SnackBar(content: Text('${f.name}: ${mapErrorMessage(t, e)}')),
        );
      } finally {
        if (temp != null && await temp.exists()) await temp.delete();
      }
    }
    if (count > 0) {
      messenger.showSnackBar(SnackBar(content: Text(t.importDone(count))));
    }
  }

  Future<void> _delete(BuildContext context, Basemap b) async {
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(t.deleteMapConfirm(b.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.cancel),
          ),
          TextButton(
            key: const Key('confirm-delete'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.delete),
          ),
        ],
      ),
    );
    if (ok == true) await store.remove(b.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final selected = store.selected.id;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  title: Text(
                    t.basemaps,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                for (final b in store.items)
                  ListTile(
                    key: Key('basemap-${b.id}'),
                    leading: Icon(
                      b.id == selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                    ),
                    title: Text(b.name),
                    subtitle: Text(_subtitle(t, b)),
                    onTap: () => store.select(b.id),
                    trailing: b.builtIn
                        ? null
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (b.sourceXml != null)
                                IconButton(
                                  key: Key('share-${b.id}'),
                                  tooltip: t.shareMapSource,
                                  icon: const Icon(Icons.qr_code_2),
                                  onPressed: () => _share(context, b),
                                ),
                              IconButton(
                                tooltip: t.delete,
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(context, b),
                              ),
                            ],
                          ),
                  ),
                const Divider(),
                ListTile(
                  key: const Key('import-map'),
                  leading: const Icon(Icons.file_open),
                  title: Text(t.importMap),
                  subtitle: Text(t.importMapHint),
                  onTap: () => _import(context),
                ),
                ListTile(
                  key: const Key('import-map-text'),
                  leading: const Icon(Icons.link),
                  title: Text(t.importMapText),
                  subtitle: Text(t.importMapTextSubtitle),
                  onTap: () => _importPasted(context),
                ),
                ListTile(
                  key: const Key('import-map-qr'),
                  leading: const Icon(Icons.qr_code_scanner),
                  title: Text(t.importMapQr),
                  subtitle: Text(t.importMapQrSubtitle),
                  onTap: () => _importQr(context),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  static String _subtitle(AppLocalizations t, Basemap b) {
    final kind = b.builtIn
        ? t.builtIn
        : switch (b.kind) {
            BasemapKind.styleUrl || BasemapKind.rasterTiles => t.sourceOnline,
            BasemapKind.mbtiles || BasemapKind.pmtiles => t.sourceOfflineFile,
          };
    return '$kind · ${t.zoomRange(b.minZoom, b.maxZoom)}';
  }
}
