import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/measure.dart' show formatDistance, signedMeters;
import 'terrain_dialogs.dart';
import 'terrain_service.dart';

/// 通視分析頁（ROADMAP 1.24）：從觀測點到目標點的地形剖面與是否看得到。
class LineOfSightPage extends StatefulWidget {
  const LineOfSightPage({
    super.key,
    required this.service,
    required this.from,
    required this.to,
    this.fromIsSelf = true,
  });

  /// 起點是否為自己的位置；量測線的剖面起點是地圖上的點（ROADMAP 1.28）。
  final bool fromIsSelf;

  final TerrainService service;
  final (double, double) from;
  final (double, double) to;

  @override
  State<LineOfSightPage> createState() => _LineOfSightPageState();
}

class _LineOfSightPageState extends State<LineOfSightPage> {
  final _observer = TextEditingController(text: '2');
  final _target = TextEditingController(text: '2');
  LineOfSightDto? _result;
  String? _error;
  (int, int)? _progress;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void dispose() {
    _observer.dispose();
    _target.dispose();
    super.dispose();
  }

  double _height(TextEditingController c) {
    final v = double.tryParse(c.text.trim());
    return v == null || !v.isFinite ? 2 : v.clamp(0, 5000).toDouble();
  }

  Future<bool> _confirmDownload(int count) async =>
      mounted && await confirmTerrainDownload(context, count);

  Future<void> _run() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _progress = null;
    });
    try {
      final r = await widget.service.analyze(
        widget.from,
        widget.to,
        observerHeightM: _height(_observer),
        targetHeightM: _height(_target),
        onDownload: (d, n) {
          if (mounted) setState(() => _progress = (d, n));
        },
        confirmDownload: _confirmDownload,
      );
      if (mounted) setState(() => _result = r);
    } catch (e) {
      if (mounted) setState(() => _error = terrainErrorCode(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _errorText(AppLocalizations t, String code) => switch (code) {
    'TERRAIN_DOWNLOAD' || 'TERRAIN_INVALID' => t.losErrorDownload,
    'TERRAIN_TOO_FAR' => t.losErrorTooFar,
    'TERRAIN_TOO_MANY_TILES' => t.losErrorTooManyTiles,
    'TERRAIN_CANCELLED' => t.losCancelled,
    'TERRAIN_MISSING' => t.losErrorMissing,
    _ => t.losErrorUnknown(code),
  };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final r = _result;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(t.losTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('los-observer-height'),
                  controller: _observer,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: t.losObserverHeight),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: const Key('los-target-height'),
                  controller: _target,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(labelText: t.losTargetHeight),
                ),
              ),
              IconButton(
                key: const Key('los-run'),
                tooltip: t.losRecalculate,
                onPressed: _busy ? null : _run,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_busy)
            Row(
              children: [
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _progress == null
                        ? t.losCalculating
                        : t.losDownloading(_progress!.$1, _progress!.$2),
                  ),
                ),
              ],
            )
          else if (_error != null)
            Text(
              _errorText(t, _error!),
              key: const Key('los-error'),
              style: TextStyle(color: scheme.error),
            )
          else if (r != null) ...[
            Row(
              children: [
                Icon(
                  r.visible ? Icons.visibility : Icons.visibility_off,
                  color: r.visible ? Colors.green : scheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    r.visible
                        ? t.losVisible
                        : (widget.fromIsSelf
                              ? t.losBlocked
                              : t.losBlockedPoints)(
                            formatDistance(r.blockedDistanceM ?? 0),
                          ),
                    key: const Key('los-verdict'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              (widget.fromIsSelf ? t.losSummary : t.losSummaryPoints)(
                formatDistance(r.distanceM),
                r.observerGroundM.round(),
                r.targetGroundM.round(),
                r.minClearanceM.round(),
              ),
            ),
            Text(
              t.losHeightDiff(
                signedMeters(r.targetGroundM - r.observerGroundM),
                formatDistance(r.distanceM),
              ),
              key: const Key('los-height-diff'),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 220,
              child: CustomPaint(
                key: const Key('los-profile'),
                painter: ProfilePainter(
                  r,
                  ground: scheme.outline,
                  visible: Colors.green,
                  blocked: scheme.error,
                ),
                size: Size.infinite,
              ),
            ),
          ],
          const SizedBox(height: 16),
          Text(t.losNote, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(t.losAttribution, style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}

/// 剖面圖：地面（填色）與視線（看得到綠色、被遮蔽後紅色）。
class ProfilePainter extends CustomPainter {
  ProfilePainter(
    this.result, {
    required this.ground,
    required this.visible,
    required this.blocked,
  });

  final LineOfSightDto result;
  final Color ground;
  final Color visible;
  final Color blocked;

  @override
  void paint(Canvas canvas, Size size) {
    final p = result.profile;
    if (p.length < 2 || size.width <= 0 || size.height <= 0) return;
    var lo = double.infinity;
    var hi = double.negativeInfinity;
    for (final q in p) {
      for (final v in [q.groundM, q.sightM]) {
        if (v < lo) lo = v;
        if (v > hi) hi = v;
      }
    }
    if (hi - lo < 10) hi = lo + 10;
    final pad = (hi - lo) * 0.08;
    lo -= pad;
    hi += pad;
    final maxD = p.last.distanceM <= 0 ? 1.0 : p.last.distanceM;
    Offset at(double d, double h) => Offset(
      d / maxD * size.width,
      size.height - (h - lo) / (hi - lo) * size.height,
    );

    final fill = Path()..moveTo(0, size.height);
    for (final q in p) {
      final o = at(q.distanceM, q.groundM);
      fill.lineTo(o.dx, o.dy);
    }
    fill
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(fill, Paint()..color = ground.withValues(alpha: 0.35));

    final blockAt = result.blockedDistanceM;
    final ok = Paint()
      ..color = visible
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final bad = Paint()
      ..color = blocked
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 1; i < p.length; i++) {
      final isBlocked = blockAt != null && p[i].distanceM > blockAt;
      canvas.drawLine(
        at(p[i - 1].distanceM, p[i - 1].sightM),
        at(p[i].distanceM, p[i].sightM),
        isBlocked ? bad : ok,
      );
    }
    if (blockAt != null) {
      final q = p.firstWhere(
        (q) => q.distanceM >= blockAt,
        orElse: () => p.last,
      );
      canvas.drawCircle(
        at(q.distanceM, q.groundM),
        5,
        Paint()..color = blocked,
      );
    }
  }

  @override
  bool shouldRepaint(ProfilePainter old) => old.result != result;
}
