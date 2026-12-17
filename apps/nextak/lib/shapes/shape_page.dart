import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/measure.dart';
import 'shape_controller.dart';

/// 圖形種類的名稱與圖示。
String shapeKindLabel(AppLocalizations t, ShapeKindDto k) => switch (k) {
  ShapeKindDto.polyline => t.shapeLine,
  ShapeKindDto.polygon => t.shapePolygon,
  ShapeKindDto.rectangle => t.shapeRectangle,
  ShapeKindDto.circle => t.shapeCircle,
};

IconData shapeKindIcon(ShapeKindDto k) => switch (k) {
  ShapeKindDto.polyline => Icons.timeline,
  ShapeKindDto.polygon => Icons.pentagon_outlined,
  ShapeKindDto.rectangle => Icons.crop_square,
  ShapeKindDto.circle => Icons.radio_button_unchecked,
};

/// 編輯結果。
typedef ShapeEdit = ({String name, int strokeArgb, bool fill, String remarks});

/// 圖形名稱、顏色、填色、備註的編輯對話框。
class ShapeEditDialog extends StatefulWidget {
  const ShapeEditDialog({
    super.key,
    required this.title,
    required this.kind,
    required this.name,
    this.strokeArgb = 0xFFFFEB3B,
    this.fill = false,
    this.remarks = '',
  });

  final String title;
  final ShapeKindDto kind;
  final String name;
  final int strokeArgb;
  final bool fill;
  final String remarks;

  static Future<ShapeEdit?> show(
    BuildContext context, {
    required String title,
    required ShapeKindDto kind,
    required String name,
    int strokeArgb = 0xFFFFEB3B,
    bool fill = false,
    String remarks = '',
  }) => showDialog<ShapeEdit>(
    context: context,
    builder: (_) => ShapeEditDialog(
      title: title,
      kind: kind,
      name: name,
      strokeArgb: strokeArgb,
      fill: fill,
      remarks: remarks,
    ),
  );

  @override
  State<ShapeEditDialog> createState() => _ShapeEditDialogState();
}

class _ShapeEditDialogState extends State<ShapeEditDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _remarks = TextEditingController(text: widget.remarks);
  late int _color = widget.strokeArgb;
  late bool _fill = widget.fill;

  @override
  void dispose() {
    _name.dispose();
    _remarks.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: const Key('shape-name'),
              controller: _name,
              decoration: InputDecoration(labelText: t.shapeName),
            ),
            const SizedBox(height: 12),
            Text(t.shapeColor),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in shapeColors)
                  InkWell(
                    key: Key('shape-color-${c.toRadixString(16)}'),
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c == _color
                              ? Theme.of(context).colorScheme.primary
                              : Colors.grey,
                          width: c == _color ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (widget.kind != ShapeKindDto.polyline)
              SwitchListTile(
                key: const Key('shape-fill'),
                contentPadding: EdgeInsets.zero,
                title: Text(t.shapeFill),
                value: _fill,
                onChanged: (v) => setState(() => _fill = v),
              ),
            TextField(
              key: const Key('shape-remarks'),
              controller: _remarks,
              decoration: InputDecoration(labelText: t.markerRemarks),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('shape-save'),
          onPressed: () {
            final name = _name.text.trim();
            Navigator.pop(context, (
              name: name.isEmpty ? widget.name : name,
              strokeArgb: _color,
              fill: _fill,
              remarks: _remarks.text.trim(),
            ));
          },
          child: Text(t.save),
        ),
      ],
    );
  }
}

/// 圖形的簡短說明（種類、點數或半徑、建立者）。
String shapeSubtitle(AppLocalizations t, MapShapeDto s, {bool own = false}) {
  final kind = shapeKindLabel(t, s.kind);
  final size = s.kind == ShapeKindDto.circle
      ? t.shapeRadius(s.radiusM.round())
      : t.shapePoints(s.points.length);
  final who = own
      ? t.shapeMine
      : (s.creatorCallsign.isNotEmpty ? s.creatorCallsign : t.shapeTeammate);
  final m = shapeMeasure(s.kind, [
    for (final p in s.points) (p.lat, p.lon),
  ], s.radiusM);
  return [kind, size, ?m, who].join(' · ');
}

/// 圖形的量測值（ROADMAP 1.28）：線段長度，或面積與周長；算不出來時為 null。
String? shapeMeasure(
  ShapeKindDto kind,
  List<(double, double)> pts,
  double radiusM,
) {
  switch (kind) {
    case ShapeKindDto.polyline:
      return pts.length < 2 ? null : formatDistance(pathLengthMeters(pts));
    case ShapeKindDto.circle:
      return radiusM <= 0 ? null : formatArea(math.pi * radiusM * radiusM);
    case ShapeKindDto.polygon:
    case ShapeKindDto.rectangle:
      if (pts.length < 3) return null;
      return '${formatArea(polygonAreaM2(pts))} · '
          '${formatDistance(pathLengthMeters(pts, closed: true))}';
  }
}

/// 圖形清單：自己的（可編輯、刪除）與隊友的（可在本機移除），點選移到地圖上。
class ShapesPage extends StatelessWidget {
  const ShapesPage({super.key, required this.controller, this.onShow});

  final ShapeController controller;
  final void Function(MapShapeDto shape)? onShow;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.shapes)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final own = controller.own;
          final received = controller.received;
          return ListView(
            children: [
              SwitchListTile(
                key: const Key('shapes-show-received'),
                title: Text(t.shapeShowReceived),
                value: controller.showReceived,
                onChanged: (v) => controller.showReceived = v,
              ),
              if (own.isEmpty && received.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(t.shapesEmpty, textAlign: TextAlign.center),
                ),
              if (own.isNotEmpty) _header(context, t.shapeMine),
              for (final s in own) _tile(context, t, s, own: true),
              if (received.isNotEmpty) _header(context, t.shapeFromTeam),
              for (final s in received) _tile(context, t, s, own: false),
            ],
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleSmall),
  );

  Widget _tile(
    BuildContext context,
    AppLocalizations t,
    MapShapeDto s, {
    required bool own,
  }) => ListTile(
    key: Key('shape-${s.uid}'),
    leading: Icon(shapeKindIcon(s.kind), color: Color(s.strokeArgb)),
    title: Text(s.name.isEmpty ? shapeKindLabel(t, s.kind) : s.name),
    subtitle: Text(shapeSubtitle(t, s, own: own)),
    onTap: onShow == null
        ? null
        : () {
            onShow!(s);
            Navigator.pop(context);
          },
    trailing: PopupMenuButton<String>(
      key: Key('shape-menu-${s.uid}'),
      onSelected: (v) => unawaited(_act(context, t, s, v)),
      itemBuilder: (_) => [
        if (own) PopupMenuItem(value: 'edit', child: Text(t.edit)),
        PopupMenuItem(
          value: 'delete',
          child: Text(own ? t.delete : t.shapeHideLocal),
        ),
      ],
    ),
  );

  Future<void> _act(
    BuildContext context,
    AppLocalizations t,
    MapShapeDto s,
    String action,
  ) async {
    switch (action) {
      case 'edit':
        final e = await ShapeEditDialog.show(
          context,
          title: t.edit,
          kind: s.kind,
          name: s.name,
          strokeArgb: s.strokeArgb | 0xFF000000,
          fill: s.fillArgb != null,
          remarks: s.remarks,
        );
        if (e == null) return;
        await controller.update(
          s.uid,
          name: e.name,
          strokeArgb: e.strokeArgb,
          fill: e.fill,
          remarks: e.remarks,
        );
      case 'delete':
        await controller.delete(s.uid);
    }
  }
}
