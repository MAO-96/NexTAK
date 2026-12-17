import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../routes/route_plan_controller.dart';
import '../routes/routes_page.dart' show routePlanSubtitle;
import '../nav/route_bridge.dart' show SharedRouteDto, TravelModeDto;
import '../src/rust/api/datapackage.dart' as rust;
import '../src/rust/api/datapackage.dart'
    show AttachmentFileDto, DataPackageDto;
import '../shapes/shape_controller.dart';
import '../shapes/shape_page.dart' show shapeKindIcon, shapeKindLabel;
import 'marker_controller.dart';

export '../src/rust/api/datapackage.dart'
    show AttachmentFileDto, DataPackageDto;

/// 資料包的打包與讀取（實作在 nextak-tak::datapackage）。測試可換成假的。
abstract class DataPackageBridge {
  Future<void> build(
    String path,
    String packageUid,
    String name,
    List<MapMarkerDto> markers,
    List<MapShapeDto> shapes,
    List<SharedRouteDto> routes,
    List<AttachmentFileDto> attachments,
  );

  /// 讀取資料包；照片解出到 `attachmentDir`。
  Future<DataPackageDto> read(
    String path,
    int markerLifetimeMs,
    String attachmentDir,
  );
}

class RustDataPackageBridge implements DataPackageBridge {
  const RustDataPackageBridge();

  @override
  Future<void> build(
    String path,
    String packageUid,
    String name,
    List<MapMarkerDto> markers,
    List<MapShapeDto> shapes,
    List<SharedRouteDto> routes,
    List<AttachmentFileDto> attachments,
  ) => rust.datapackageBuild(
    path: path,
    packageUid: packageUid,
    name: name,
    markers: markers,
    shapes: shapes,
    routes: routes,
    attachments: attachments,
  );

  @override
  Future<DataPackageDto> read(
    String path,
    int markerLifetimeMs,
    String attachmentDir,
  ) => rust.datapackageRead(
    path: path,
    markerLifetimeMs: markerLifetimeMs,
    attachmentDir: attachmentDir,
  );
}

/// 存檔與選檔（測試可換成假的）。
abstract class DataPackageFiles {
  /// 讓使用者選位置儲存；回傳是否已儲存。
  Future<bool> save(String fileName, Uint8List bytes);

  /// 讓使用者選一個 ZIP；回傳可讀的路徑（取消為 null）。
  Future<String?> pick();
}

class PickerDataPackageFiles implements DataPackageFiles {
  const PickerDataPackageFiles();

  @override
  Future<bool> save(String fileName, Uint8List bytes) async =>
      await FilePicker.saveFile(
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/zip',
      ) !=
      null;

  @override
  Future<String?> pick() async {
    final r = await FilePicker.pickFiles(type: FileType.any);
    return r.firstOrNull?.path;
  }
}

/// 任務資料包（ROADMAP 1.12）：選標記與繪圖打包成 TAK 相容的 ZIP（可給 ATAK 匯入或傳給隊友），
/// 以及匯入別人的資料包。
class DataPackagePage extends StatefulWidget {
  const DataPackagePage({
    super.key,
    required this.markers,
    this.shapes,
    this.routes,
    required this.workDir,
    this.bridge = const RustDataPackageBridge(),
    this.files = const PickerDataPackageFiles(),
  });

  final MarkerController markers;

  /// 繪圖（ROADMAP 1.14）；null 時只處理標記。
  final ShapeController? shapes;

  /// 規劃路線（ROADMAP 1.18）；null 時不處理路線。
  final RoutePlanController? routes;

  /// 打包時的暫存資料夾（App 快取）。
  final Directory workDir;
  final DataPackageBridge bridge;
  final DataPackageFiles files;

  @override
  State<DataPackagePage> createState() => _DataPackagePageState();
}

class _DataPackagePageState extends State<DataPackagePage> {
  late final _name = TextEditingController(
    text: 'NexTAK ${_stamp(DateTime.now())}',
  );
  final Set<String> _selected = {};
  bool _busy = false;

  static String _two(int v) => v.toString().padLeft(2, '0');
  static String _stamp(DateTime t) =>
      '${t.year}${_two(t.month)}${_two(t.day)}-${_two(t.hour)}${_two(t.minute)}';

  @override
  void initState() {
    super.initState();
    _selected.addAll(widget.markers.markers.map((m) => m.uid));
    _selected.addAll(_shapes.map((s) => s.uid));
    _selected.addAll(_routes.map((r) => r.uid));
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  List<MapShapeDto> get _shapes => widget.shapes?.own ?? const [];
  List<PlannedRoute> get _routes => widget.routes?.routes ?? const [];

  bool get _anySelected =>
      widget.markers.markers.any((m) => _selected.contains(m.uid)) ||
      _shapes.any((s) => _selected.contains(s.uid)) ||
      _routes.any((r) => _selected.contains(r.uid));

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export() async {
    final t = AppLocalizations.of(context);
    final list = widget.markers.markers
        .where((m) => _selected.contains(m.uid))
        .toList();
    final shapes = _shapes.where((s) => _selected.contains(s.uid)).toList();
    final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
    final routes = [
      for (final r in _routes)
        if (_selected.contains(r.uid))
          r.toShared(
            nowMs,
            RoutePlanController.sharedLifetime,
            keepTimestamp: true,
          ),
    ];
    if (list.isEmpty && shapes.isEmpty && routes.isEmpty) return;
    setState(() => _busy = true);
    final name = _name.text.trim().isEmpty ? 'NexTAK' : _name.text.trim();
    final now = DateTime.now();
    final file = File(
      '${widget.workDir.path}/datapackage-${now.microsecondsSinceEpoch}.zip',
    );
    try {
      await widget.workDir.create(recursive: true);
      await widget.bridge.build(
        file.path,
        'NEXTAK-DP-${now.microsecondsSinceEpoch}',
        name,
        list,
        shapes,
        routes,
        [
          for (final m in list)
            if (widget.markers.photoPath(m.uid) case final p?)
              AttachmentFileDto(markerUid: m.uid, path: p),
        ],
      );
      final safe = name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final saved = await widget.files.save(
        '$safe.zip',
        await file.readAsBytes(),
      );
      if (saved && mounted) {
        _toast(
          t.dataPackageExported(list.length + shapes.length + routes.length),
        );
      }
    } catch (_) {
      if (mounted) _toast(t.dataPackageExportFailed);
    } finally {
      if (await file.exists()) await file.delete();
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final t = AppLocalizations.of(context);
    final path = await widget.files.pick();
    if (path == null || !mounted) return;
    setState(() => _busy = true);
    final attachDir = Directory(
      '${widget.workDir.path}/datapackage-import-'
      '${DateTime.now().microsecondsSinceEpoch}',
    );
    DataPackageDto? read;
    try {
      final p = read = await widget.bridge.read(
        path,
        MarkerController.lifetime.inMilliseconds,
        attachDir.path,
      );
      if (!mounted) return;
      final shapeCount = widget.shapes == null ? 0 : p.shapes.length;
      final routeCount = widget.routes == null ? 0 : p.routes.length;
      if (p.markers.isEmpty && shapeCount == 0 && routeCount == 0) {
        _toast(t.dataPackageNothing(p.skipped));
        return;
      }
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(p.name.isEmpty ? t.dataPackage : p.name),
          content: Text(
            t.dataPackageImportConfirm(
              p.markers.length + shapeCount + routeCount,
              p.skipped +
                  p.shapes.length -
                  shapeCount +
                  p.routes.length -
                  routeCount,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t.cancel),
            ),
            FilledButton(
              key: const Key('datapackage-import-confirm'),
              onPressed: () => Navigator.pop(c, true),
              child: Text(t.importAction),
            ),
          ],
        ),
      );
      if (ok != true) return;
      final n = await widget.markers.importMarkers(
        p.markers,
        photos: {for (final a in p.attachments) a.markerUid: a.path},
      );
      final ns = await widget.shapes?.importShapes(p.shapes) ?? 0;
      final nr = await widget.routes?.importRoutes(p.routes) ?? 0;
      if (mounted) _toast(t.dataPackageImported(n + ns + nr));
    } catch (_) {
      if (mounted) _toast(t.dataPackageImportFailed);
    } finally {
      // 照片已複製到標記資料夾；清掉解出的暫存檔。
      if (read != null && read.attachments.isNotEmpty) {
        try {
          await attachDir.delete(recursive: true);
        } on FileSystemException {
          // 暫存資料夾，系統之後也會清。
        }
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final markers = widget.markers.markers;
    final shapes = _shapes;
    final routes = _routes;
    return Scaffold(
      appBar: AppBar(title: Text(t.dataPackage)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(t.dataPackageHint),
            ),
            ListTile(
              leading: const Icon(Icons.file_open_outlined),
              title: Text(t.dataPackageImport),
              onTap: _busy ? null : () => unawaited(_import()),
              key: const Key('datapackage-import'),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('datapackage-name'),
                controller: _name,
                decoration: InputDecoration(labelText: t.dataPackageName),
              ),
            ),
            if (markers.isEmpty && shapes.isEmpty && routes.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(t.dataPackageNoMarkers),
              ),
            for (final m in markers)
              CheckboxListTile(
                key: Key('datapackage-marker-${m.uid}'),
                value: _selected.contains(m.uid),
                title: Text(m.name),
                subtitle: m.remarks.isEmpty ? null : Text(m.remarks),
                secondary: widget.markers.photoPath(m.uid) == null
                    ? null
                    : const Icon(Icons.photo_outlined),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(m.uid);
                  } else {
                    _selected.remove(m.uid);
                  }
                }),
              ),
            for (final s in shapes)
              CheckboxListTile(
                key: Key('datapackage-shape-${s.uid}'),
                value: _selected.contains(s.uid),
                title: Text(
                  s.name.isEmpty ? shapeKindLabel(t, s.kind) : s.name,
                ),
                subtitle: Text(shapeKindLabel(t, s.kind)),
                secondary: Icon(shapeKindIcon(s.kind)),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(s.uid);
                  } else {
                    _selected.remove(s.uid);
                  }
                }),
              ),
            for (final r in routes)
              CheckboxListTile(
                key: Key('datapackage-route-${r.uid}'),
                value: _selected.contains(r.uid),
                title: Text(r.name),
                subtitle: Text(routePlanSubtitle(t, r)),
                secondary: Icon(
                  r.mode == TravelModeDto.drive
                      ? Icons.directions_car
                      : Icons.directions_walk,
                ),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    _selected.add(r.uid);
                  } else {
                    _selected.remove(r.uid);
                  }
                }),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                key: const Key('datapackage-export'),
                onPressed: _busy || !_anySelected
                    ? null
                    : () => unawaited(_export()),
                icon: const Icon(Icons.archive_outlined),
                label: Text(t.dataPackageExport),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
