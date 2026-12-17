import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../emergency/emergency_controller.dart' show EmergencyKindDto;
import '../emergency/emergency_page.dart' show emergencyLabel;
import '../l10n/app_localizations.dart';
import '../map/nextak_map.dart';
import '../ui/theme.dart';
import 'aar_recorder.dart';

String _clock(int ms) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
}

String _date(int ms) {
  final t = DateTime.fromMillisecondsSinceEpoch(ms);
  String two(int v) => v.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

String _duration(int ms) {
  final d = Duration(milliseconds: ms < 0 ? 0 : ms);
  final h = d.inHours;
  final m = d.inMinutes % 60;
  final s = d.inSeconds % 60;
  return h > 0
      ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
      : '$m:${s.toString().padLeft(2, '0')}';
}

String _kindLabel(AppLocalizations t, String name) {
  for (final k in EmergencyKindDto.values) {
    if (k.name == name) return emergencyLabel(t, k);
  }
  return name;
}

/// 行動後檢討（ROADMAP 1.21）：開始／停止記錄、記錄清單。
class AarPage extends StatelessWidget {
  const AarPage({super.key, required this.recorder, required this.mapStyle});

  final AarRecorder recorder;
  final String mapStyle;

  Future<void> _start(BuildContext context, AppLocalizations t) async {
    final ctrl = TextEditingController(
      text: t.aarDefaultName(_date(DateTime.now().millisecondsSinceEpoch)),
    );
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.aarStart),
        content: TextField(
          key: const Key('aar-name'),
          controller: ctrl,
          decoration: InputDecoration(labelText: t.aarName),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t.cancel)),
          FilledButton(
            key: const Key('aar-start-confirm'),
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: Text(t.aarStart),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null) return;
    await recorder.start(name.isEmpty ? t.aar : name);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.aar)),
      body: ListenableBuilder(
        listenable: recorder,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(t.aarHint),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: recorder.recording
                  ? FilledButton.icon(
                      key: const Key('aar-stop'),
                      style: FilledButton.styleFrom(
                        backgroundColor: NexTakColors.danger,
                      ),
                      onPressed: () => unawaited(recorder.stop()),
                      icon: const Icon(Icons.stop),
                      label: Text(
                        t.aarStop(
                          _duration(
                            DateTime.now().toUtc().millisecondsSinceEpoch -
                                (recorder.activeStartMs ?? 0),
                          ),
                        ),
                      ),
                    )
                  : FilledButton.icon(
                      key: const Key('aar-start'),
                      onPressed: () => unawaited(_start(context, t)),
                      icon: const Icon(Icons.fiber_manual_record),
                      label: Text(t.aarStart),
                    ),
            ),
            if (recorder.recordings.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(t.aarEmpty),
              ),
            for (final s in recorder.recordings)
              ListTile(
                key: Key('aar-${s.id}'),
                leading: Icon(
                  s.id == recorder.activeId
                      ? Icons.fiber_manual_record
                      : Icons.history,
                  color: s.id == recorder.activeId ? NexTakColors.danger : null,
                ),
                title: Text(s.name),
                subtitle: Text(
                  '${_date(s.startMs)} · '
                  '${_duration((s.endMs ?? s.startMs) - s.startMs)} · '
                  '${(s.bytes / 1024).ceil()} KB',
                ),
                onTap: s.id == recorder.activeId
                    ? null
                    : () async {
                        final rec = await AarRecording.load(s.file);
                        if (!context.mounted) return;
                        if (rec == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(t.aarLoadFailed)),
                          );
                          return;
                        }
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => AarReplayPage(
                              recording: rec,
                              mapStyle: mapStyle,
                            ),
                          ),
                        );
                      },
                trailing: s.id == recorder.activeId
                    ? null
                    : IconButton(
                        key: Key('aar-delete-${s.id}'),
                        icon: const Icon(Icons.delete_outline),
                        tooltip: t.delete,
                        onPressed: () => unawaited(recorder.delete(s)),
                      ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 重播：地圖上依時間顯示每個人的位置與近 10 分鐘軌跡，下方為時間軸與事件。
class AarReplayPage extends StatefulWidget {
  const AarReplayPage({
    super.key,
    required this.recording,
    required this.mapStyle,
  });

  final AarRecording recording;
  final String mapStyle;

  @override
  State<AarReplayPage> createState() => _AarReplayPageState();
}

class _AarReplayPageState extends State<AarReplayPage> {
  static const speeds = [1, 10, 60, 300];
  static const trailWindow = Duration(minutes: 10);
  static const tick = Duration(milliseconds: 250);

  late int _t = widget.recording.startMs;
  int _speed = 60;
  Timer? _timer;
  NexTakMapController? _map;
  bool _centered = false;

  AarRecording get _rec => widget.recording;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _togglePlay() {
    if (_timer != null) {
      _timer!.cancel();
      setState(() => _timer = null);
      return;
    }
    if (_t >= _rec.endMs) _t = _rec.startMs;
    _timer = Timer.periodic(tick, (_) {
      final next = _t + tick.inMilliseconds * _speed;
      if (next >= _rec.endMs) {
        _timer?.cancel();
        _timer = null;
        _seek(_rec.endMs);
      } else {
        _seek(next);
      }
    });
    setState(() {});
  }

  void _seek(int t) {
    if (!mounted) return;
    setState(() => _t = t.clamp(_rec.startMs, _rec.endMs));
    _syncMap();
  }

  void _syncMap() {
    final map = _map;
    if (map == null) return;
    final pos = _rec.positionsAt(_t);
    final alerts = _rec.activeAlertsAt(_t);
    unawaited(
      map.setUnits([
        for (final e in pos.values)
          MapUnit(
            id: e.uid,
            lat: e.lat!,
            lon: e.lon!,
            label: _rec.callsigns[e.uid] ?? e.uid,
            kind: e.uid == AarRecorder.selfUid
                ? MapUnitKind.self
                : MapUnitKind.contact,
          ),
        for (final a in alerts.values)
          if (a.hasPosition)
            MapUnit(
              id: 'sos:${a.uid}',
              lat: a.lat!,
              lon: a.lon!,
              label: 'SOS ${a.callsign}',
              kind: MapUnitKind.emergency,
            ),
      ]),
    );
    unawaited(
      map.setRoutes([
        for (final e in _rec.trailsAt(_t, trailWindow).entries)
          if (e.value.length >= 2)
            MapRoute(
              id: 'aar:${e.key}',
              points: e.value,
              kind: MapRouteKind.track,
            ),
      ]),
    );
    if (!_centered && pos.isNotEmpty) {
      _centered = true;
      final first = pos.values.first;
      unawaited(map.moveTo(first.lat!, first.lon!, zoom: 15));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final total = _rec.endMs - _rec.startMs;
    final timeline = _rec.timelineUntil(_t).reversed.take(30).toList();
    return Scaffold(
      appBar: AppBar(title: Text(_rec.name.isEmpty ? t.aar : _rec.name)),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: NexTakMap(
              style: widget.mapStyle,
              onReady: (c) {
                _map = c;
                // 初始畫面：第一個有位置的時間點。
                final firstPos = _rec.events
                    .where((e) => e.kind == AarEventKind.position)
                    .firstOrNull;
                if (firstPos != null && _t == _rec.startMs) {
                  _t = firstPos.atMs;
                }
                _syncMap();
              },
            ),
          ),
          Material(
            color: NexTakColors.hud,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
              child: Row(
                children: [
                  IconButton(
                    key: const Key('aar-play'),
                    icon: Icon(_timer == null ? Icons.play_arrow : Icons.pause),
                    onPressed: total <= 0 ? null : _togglePlay,
                  ),
                  Text('${_clock(_t)}  (${_duration(_t - _rec.startMs)})'),
                  const Spacer(),
                  DropdownButton<int>(
                    key: const Key('aar-speed'),
                    value: _speed,
                    onChanged: (v) => setState(() => _speed = v ?? _speed),
                    items: [
                      for (final s in speeds)
                        DropdownMenuItem(value: s, child: Text('${s}x')),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Material(
            color: NexTakColors.hud,
            child: Slider(
              key: const Key('aar-slider'),
              min: 0,
              max: total <= 0 ? 1 : total.toDouble(),
              value: (_t - _rec.startMs)
                  .clamp(0, total <= 0 ? 1 : total)
                  .toDouble(),
              onChanged: total <= 0
                  ? null
                  : (v) => _seek(_rec.startMs + v.round()),
            ),
          ),
          Expanded(
            flex: 2,
            child: timeline.isEmpty
                ? Center(child: Text(t.aarNoEvents))
                : ListView(
                    children: [
                      for (final e in timeline)
                        ListTile(
                          dense: true,
                          leading: Icon(
                            e.kind == AarEventKind.chat
                                ? Icons.chat_bubble_outline
                                : Icons.sos,
                            color: e.kind == AarEventKind.emergency
                                ? NexTakColors.danger
                                : null,
                          ),
                          title: Text(
                            e.kind == AarEventKind.chat
                                ? '${e.callsign}: ${e.text}'
                                : e.cancelled
                                ? t.aarAlertCancelled(e.callsign)
                                : t.aarAlert(e.callsign, _kindLabel(t, e.text)),
                          ),
                          subtitle: Text(_clock(e.atMs)),
                          onTap: () => _seek(e.atMs),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
