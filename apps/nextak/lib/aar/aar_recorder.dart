import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// 行動後檢討（AAR，ROADMAP 1.21）：記錄任務期間自己與隊友的位置、聊天與緊急警報，
/// 之後在地圖上依時間重播。每次記錄一個 JSON Lines 檔：
/// `<ApplicationSupport>/aar/<id>.jsonl`，第一行為標頭。只存在本機。
enum AarEventKind { position, chat, emergency }

@immutable
class AarEvent {
  const AarEvent({
    required this.kind,
    required this.atMs,
    required this.uid,
    required this.callsign,
    this.lat,
    this.lon,
    this.text = '',
    this.cancelled = false,
  });

  final AarEventKind kind;
  final int atMs;
  final String uid;
  final String callsign;
  final double? lat;
  final double? lon;

  /// 聊天內容或警報種類。
  final String text;

  /// 警報已取消。
  final bool cancelled;

  bool get hasPosition => lat != null && lon != null;

  Map<String, Object?> toJson() => {
    'k': switch (kind) {
      AarEventKind.position => 'p',
      AarEventKind.chat => 'c',
      AarEventKind.emergency => 'e',
    },
    't': atMs,
    'u': uid,
    'n': callsign,
    if (lat != null) 'a': lat,
    if (lon != null) 'o': lon,
    if (text.isNotEmpty) 'x': text,
    if (cancelled) 'z': true,
  };

  static AarEvent? fromJson(Object? j) {
    if (j is! Map) return null;
    final kind = switch (j['k']) {
      'p' => AarEventKind.position,
      'c' => AarEventKind.chat,
      'e' => AarEventKind.emergency,
      _ => null,
    };
    final t = j['t'];
    final u = j['u'];
    if (kind == null || t is! int || u is! String) return null;
    final a = j['a'];
    final o = j['o'];
    final e = AarEvent(
      kind: kind,
      atMs: t,
      uid: u,
      callsign: j['n'] is String ? j['n'] as String : '',
      lat: a is num ? a.toDouble() : null,
      lon: o is num ? o.toDouble() : null,
      text: j['x'] is String ? j['x'] as String : '',
      cancelled: j['z'] == true,
    );
    if (kind == AarEventKind.position && !e.hasPosition) return null;
    return e;
  }
}

/// 一份記錄的摘要（清單用）。
@immutable
class AarSummary {
  const AarSummary({
    required this.id,
    required this.name,
    required this.startMs,
    required this.file,
    this.endMs,
    this.bytes = 0,
  });

  final String id;
  final String name;
  final int startMs;
  final int? endMs;
  final File file;
  final int bytes;
}

/// 讀進來的完整記錄。
class AarRecording {
  AarRecording({
    required this.name,
    required this.startMs,
    required this.endMs,
    required this.events,
  });

  final String name;
  final int startMs;
  final int endMs;

  /// 依時間排序。
  final List<AarEvent> events;

  /// 單位 uid → 呼號（最後看到的）。
  late final Map<String, String> callsigns = {
    for (final e in events)
      if (e.callsign.isNotEmpty) e.uid: e.callsign,
  };

  int _indexAfter(int t) {
    var lo = 0;
    var hi = events.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (events[mid].atMs <= t) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// 時間 [t] 時每個單位最後的位置。
  Map<String, AarEvent> positionsAt(int t) {
    final out = <String, AarEvent>{};
    final end = _indexAfter(t);
    for (var i = 0; i < end; i++) {
      final e = events[i];
      if (e.kind == AarEventKind.position) out[e.uid] = e;
    }
    return out;
  }

  /// 時間 [t] 之前 [window] 內每個單位的軌跡。
  Map<String, List<(double, double)>> trailsAt(int t, Duration window) {
    final out = <String, List<(double, double)>>{};
    final from = t - window.inMilliseconds;
    final end = _indexAfter(t);
    for (var i = _indexAfter(from - 1); i < end; i++) {
      final e = events[i];
      if (e.kind != AarEventKind.position) continue;
      (out[e.uid] ??= []).add((e.lat!, e.lon!));
    }
    return out;
  }

  /// 時間 [t] 時仍在發出的緊急警報（uid → 最後一筆）。
  Map<String, AarEvent> activeAlertsAt(int t) {
    final out = <String, AarEvent>{};
    final end = _indexAfter(t);
    for (var i = 0; i < end; i++) {
      final e = events[i];
      if (e.kind != AarEventKind.emergency) continue;
      if (e.cancelled) {
        out.remove(e.uid);
      } else {
        out[e.uid] = e;
      }
    }
    return out;
  }

  /// 時間 [t] 以前（含）的聊天與警報，新的在後。
  List<AarEvent> timelineUntil(int t) => [
    for (final e in events.take(_indexAfter(t)))
      if (e.kind != AarEventKind.position) e,
  ];

  static Future<AarRecording?> load(File f) async {
    try {
      // 寫到一半被結束時，最後一個中文字可能不完整：容許不合法的 UTF-8。
      final lines = const LineSplitter().convert(
        utf8.decode(await f.readAsBytes(), allowMalformed: true),
      );
      if (lines.isEmpty) return null;
      final h = jsonDecode(lines.first);
      if (h is! Map || h['k'] != 'h' || h['start'] is! int) return null;
      final events = <AarEvent>[];
      for (final l in lines.skip(1)) {
        if (l.trim().isEmpty) continue;
        try {
          final e = AarEvent.fromJson(jsonDecode(l));
          if (e != null) events.add(e);
        } on FormatException {
          // 最後一行可能寫到一半（App 被結束）：略過。
        }
      }
      events.sort((a, b) => a.atMs.compareTo(b.atMs));
      final start = h['start'] as int;
      final end = events.isEmpty ? start : math.max(start, events.last.atMs);
      return AarRecording(
        name: h['name'] is String ? h['name'] as String : '',
        startMs: start,
        endMs: end,
        events: events,
      );
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }
}

/// 記錄器：開始後把事件附加到檔案。位置每個單位至少間隔 [minInterval] 且移動
/// [minDistanceM] 以上才記一筆，避免檔案過大。
class AarRecorder extends ChangeNotifier {
  AarRecorder({this.rootDir, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Directory? rootDir;
  final DateTime Function() _clock;

  static const minInterval = Duration(seconds: 5);
  static const minDistanceM = 5.0;
  static const selfUid = '__self';

  /// 記錄中的檔案；事件先放緩衝，定期依序附加到檔尾（不與寫入衝突）。
  File? _file;
  final List<String> _buffer = [];
  Future<void> _writing = Future.value();
  String? _activeId;
  int? _activeStart;
  String _activeName = '';
  final Map<String, AarEvent> _lastPos = {};
  final Set<String> _seenChat = {};
  Timer? _flushTimer;
  List<AarSummary> _list = const [];

  bool get recording => _file != null;
  String? get activeId => _activeId;
  int? get activeStartMs => _activeStart;
  String get activeName => _activeName;
  List<AarSummary> get recordings => _list;

  Directory? get _dir => rootDir;

  int get _now => _clock().toUtc().millisecondsSinceEpoch;

  Future<void> init() => refresh();

  /// 重新讀取記錄清單（新的在前）。
  Future<void> refresh() async {
    final d = _dir;
    if (d == null || !await d.exists()) {
      _list = const [];
      notifyListeners();
      return;
    }
    final out = <AarSummary>[];
    await for (final f in d.list()) {
      if (f is! File || !f.path.endsWith('.jsonl')) continue;
      final s = await _summary(f);
      if (s != null) out.add(s);
    }
    out.sort((a, b) => b.startMs.compareTo(a.startMs));
    _list = out;
    notifyListeners();
  }

  Future<AarSummary?> _summary(File f) async {
    try {
      final first = await f
          .openRead(0, 4096)
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .first;
      final h = jsonDecode(first);
      if (h is! Map || h['k'] != 'h' || h['start'] is! int) return null;
      final name = f.uri.pathSegments.last;
      return AarSummary(
        id: name.substring(0, name.length - '.jsonl'.length),
        name: h['name'] is String ? h['name'] as String : '',
        startMs: h['start'] as int,
        endMs: (await f.lastModified()).toUtc().millisecondsSinceEpoch,
        file: f,
        bytes: await f.length(),
      );
    } on Object {
      return null;
    }
  }

  /// 開始記錄；已在記錄時不動作。
  Future<void> start(String name) async {
    final d = _dir;
    if (d == null || recording) return;
    await d.create(recursive: true);
    final now = _now;
    final id = 'aar-$now';
    final file = File('${d.path}/$id.jsonl');
    await file.writeAsString(
      '${jsonEncode({'k': 'h', 'v': 1, 'name': name, 'start': now})}\n',
    );
    _file = file;
    _buffer.clear();
    _activeId = id;
    _activeStart = now;
    _activeName = name;
    _lastPos.clear();
    _seenChat.clear();
    _flushTimer = Timer.periodic(
      const Duration(seconds: 10),
      (_) => unawaited(_flush()),
    );
    notifyListeners();
    await refresh();
  }

  Future<void> stop() async {
    if (_file == null) return;
    _flushTimer?.cancel();
    _flushTimer = null;
    await _flush();
    _file = null;
    _activeId = null;
    _activeStart = null;
    notifyListeners();
    await refresh();
  }

  void _write(AarEvent e) {
    if (_file == null) return;
    _buffer.add(jsonEncode(e.toJson()));
  }

  /// 把緩衝依序附加到檔案；寫入失敗（例如空間不足）時丟掉這批，繼續記錄。
  Future<void> _flush() {
    final f = _file;
    if (f == null || _buffer.isEmpty) return _writing;
    final data = '${_buffer.join('\n')}\n';
    _buffer.clear();
    return _writing = _writing
        .then((_) => f.writeAsString(data, mode: FileMode.append))
        .catchError((Object _) => f);
  }

  /// 位置（自己用 [selfUid]）。[atMs] 省略時用現在時間。
  void position(
    String uid,
    String callsign,
    double lat,
    double lon, {
    int? atMs,
  }) {
    if (!recording || !lat.isFinite || !lon.isFinite) return;
    if (lat == 0 && lon == 0) return;
    final t = atMs ?? _now;
    // 記錄開始前就沒有更新的隊友（舊位置）不記。
    if (t < (_activeStart ?? 0) - const Duration(minutes: 1).inMilliseconds) {
      return;
    }
    final last = _lastPos[uid];
    if (last != null) {
      if (t - last.atMs < minInterval.inMilliseconds) return;
      if (_distanceM(last.lat!, last.lon!, lat, lon) < minDistanceM &&
          t - last.atMs < const Duration(minutes: 1).inMilliseconds) {
        return;
      }
    }
    final e = AarEvent(
      kind: AarEventKind.position,
      atMs: t,
      uid: uid,
      callsign: callsign,
      lat: lat,
      lon: lon,
    );
    _lastPos[uid] = e;
    _write(e);
  }

  /// 聊天訊息（同一則只記一次）。
  void chat(
    String messageId,
    String uid,
    String callsign,
    String text,
    int atMs,
  ) {
    if (!recording || !_seenChat.add(messageId)) return;
    // 記錄開始前的歷史訊息不記。
    if (atMs <
        (_activeStart ?? 0) - const Duration(minutes: 1).inMilliseconds) {
      return;
    }
    _write(
      AarEvent(
        kind: AarEventKind.chat,
        atMs: atMs,
        uid: uid,
        callsign: callsign,
        text: text,
      ),
    );
  }

  /// 緊急警報開始或取消。
  void emergency(
    String uid,
    String callsign,
    String kind, {
    double? lat,
    double? lon,
    bool cancelled = false,
  }) {
    if (!recording) return;
    _write(
      AarEvent(
        kind: AarEventKind.emergency,
        atMs: _now,
        uid: uid,
        callsign: callsign,
        lat: lat,
        lon: lon,
        text: kind,
        cancelled: cancelled,
      ),
    );
  }

  Future<void> delete(AarSummary s) async {
    if (s.id == _activeId) return;
    try {
      await s.file.delete();
    } on FileSystemException {
      // 已不存在。
    }
    await refresh();
  }

  static double _distanceM(double la1, double lo1, double la2, double lo2) {
    const r = 6371008.8;
    final p1 = la1 * math.pi / 180;
    final p2 = la2 * math.pi / 180;
    final dp = p2 - p1;
    final dl = (lo2 - lo1) * math.pi / 180;
    final h =
        math.sin(dp / 2) * math.sin(dp / 2) +
        math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(h)));
  }

  @override
  void dispose() {
    _flushTimer?.cancel();
    unawaited(_flush());
    super.dispose();
  }
}
