import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../chat/chat_hub.dart';
import 'casualty_json.dart';
import '../src/rust/api/casualty.dart' as rust;
import '../src/rust/api/casualty.dart';

export '../src/rust/api/casualty.dart'
    show
        AvpuDto,
        BreathingDto,
        CasualtyReportDto,
        InjuryDto,
        MilTimeDto,
        MistDto,
        NineLineDto,
        PrecedenceDto,
        SideDto,
        SiteDto,
        TransportDto,
        TreatmentDto,
        VitalsDto;

/// 傷患回報文字的產生與解析（實作在 nextak-model::casualty）。測試可換成假的。
abstract class CasualtyBridge {
  String mistText(MistDto mist);

  /// Mesh 精簡格式，一或兩則；太長丟出錯誤。
  List<String> mistCompact(MistDto mist);
  String nineLineText(NineLineDto n);
  String nineLineCompact(NineLineDto n);
  String cancelText(MilTimeDto time);
  CasualtyReportDto? parse(String text);
  MistDto mergeParts(MistDto a, MistDto b);
  MilTimeDto time(int utcMs, int offsetMinutes);
}

class RustCasualtyBridge implements CasualtyBridge {
  const RustCasualtyBridge();

  @override
  String mistText(MistDto mist) => rust.casualtyMistText(mist: mist);

  @override
  List<String> mistCompact(MistDto mist) =>
      rust.casualtyMistCompact(mist: mist);

  @override
  String nineLineText(NineLineDto n) => rust.casualtyNineLineText(nineLine: n);

  @override
  String nineLineCompact(NineLineDto n) =>
      rust.casualtyNineLineCompact(nineLine: n);

  @override
  String cancelText(MilTimeDto time) => rust.casualtyCancelText(time: time);

  @override
  CasualtyReportDto? parse(String text) => rust.casualtyParse(text: text);

  @override
  MistDto mergeParts(MistDto a, MistDto b) =>
      rust.casualtyMergeParts(a: a, b: b);

  @override
  MilTimeDto time(int utcMs, int offsetMinutes) =>
      rust.casualtyTime(utcMs: utcMs, offsetMinutes: offsetMinutes);
}

/// 自己建立的一位傷患。
class OwnCasualty {
  OwnCasualty({
    required this.id,
    required this.seq,
    required this.mist,
    required this.createdMs,
    this.lat,
    this.lon,
    this.sentMs,
  });

  final String id;

  /// 固定序號（建立時決定，不隨排序改變），收件端以送出者＋序號辨認同一位傷患。
  final int seq;
  MistDto mist;
  final double? lat;
  final double? lon;
  final int createdMs;

  /// 最後一次送出的時間；沒送過為 null。
  int? sentMs;

  bool get ready => mist.precedence != null && mist.transport != null;
}

/// 收到的傷患回報（MIST 或 9-Line）。
class ReceivedReport {
  ReceivedReport({
    required this.key,
    required this.senderUid,
    required this.callsign,
    required this.receivedMs,
    required this.raw,
    this.mist,
    this.nineLine,
    this.compact = false,
  });

  final String key;

  /// 來自 Mesh 精簡格式（可能省略了數值與備註）。
  final bool compact;
  final String senderUid;
  final String callsign;
  final int receivedMs;

  /// 原文（MIST 拆兩則時為兩則合併）。
  final String raw;
  final MistDto? mist;
  final NineLineDto? nineLine;
}

/// 傷患回報設定（團隊預設值由使用者自己填）。
class CasualtySettings {
  const CasualtySettings({
    this.zulu = false,
    this.peacetime = false,
    this.frequency = '',
    this.callsign = '',
  });

  /// 傳出時間用 Zulu（UTC）；否則用本機時區。
  final bool zulu;

  /// 平時版 9-Line（第 6、9 行為文字）；否則戰時版。
  final bool peacetime;

  /// 9-Line 第 2 行預設頻率與呼號。
  final String frequency;
  final String callsign;

  Map<String, dynamic> toJson() => {
    'zulu': zulu,
    'peacetime': peacetime,
    'frequency': frequency,
    'callsign': callsign,
  };

  static CasualtySettings fromJson(Map<String, dynamic> j) => CasualtySettings(
    zulu: j['zulu'] == true,
    peacetime: j['peacetime'] == true,
    frequency: j['frequency'] is String ? j['frequency'] as String : '',
    callsign: j['callsign'] is String ? j['callsign'] as String : '',
  );
}

/// 送出結果。
enum CasualtySendResult {
  sent,

  /// 沒有連線（TAK Server 與 Mesh 都沒連上）。
  noLink,

  /// 缺後送等級或搬運方式。
  incomplete,

  /// Mesh 精簡格式放不下（只經 Mesh 送出時）。
  tooLong,
}

/// 傷患回報（ADR-012，ROADMAP 1.2）：自己建立的傷患與 9-Line、經 TAK 聊天（多行文字）
/// 與 Mesh（精簡格式）送出、解析收到的回報。
class CasualtyController extends ChangeNotifier {
  CasualtyController({
    this.rootDir,
    required this.bridge,
    this.tak,
    this.mesh,
    DateTime Function()? clock,
    Duration Function()? localOffset,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _localOffset = localOffset ?? (() => DateTime.now().timeZoneOffset),
       _random = random ?? Random.secure();

  /// 存檔資料夾；null 時不存檔（測試用）。
  final Directory? rootDir;
  final CasualtyBridge bridge;

  /// TAK Server 聊天（多行文字）。
  final ChatHub? tak;

  /// Mesh 聊天（精簡格式）。
  final ChatHub? mesh;
  final DateTime Function() _clock;
  final Duration Function() _localOffset;
  final Random _random;

  final List<OwnCasualty> _own = [];
  NineLineDto? _request;
  int? _requestSentMs;
  CasualtySettings _settings = const CasualtySettings();
  final Map<String, ReceivedReport> _received = {};
  final Map<String, (MistDto, String, int)> _pendingParts = {};
  Future<void> _settingsSaving = Future.value();

  /// 拆兩則的另一半最多等多久（毫秒）。
  static const _partWindowMs = 10 * 60 * 1000;
  final Set<String> _seen = {};
  Future<void> _saving = Future.value();

  CasualtySettings get settings => _settings;

  /// 自己的傷患，依後送等級（緊急在前）再依建立時間排序。
  List<OwnCasualty> get casualties {
    final list = List.of(_own);
    list.sort((a, b) {
      final pa = a.mist.precedence?.index ?? 9;
      final pb = b.mist.precedence?.index ?? 9;
      return pa != pb ? pa.compareTo(pb) : a.createdMs.compareTo(b.createdMs);
    });
    return list;
  }

  OwnCasualty? byId(String id) {
    for (final c in _own) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 目前的 9-Line 請求（送出過才有）。
  NineLineDto? get request => _request;
  int? get requestSentMs => _requestSentMs;

  /// 收到的回報，新的在前。
  List<ReceivedReport> get received {
    final list = _received.values.toList()
      ..sort((a, b) => b.receivedMs.compareTo(a.receivedMs));
    return list;
  }

  bool get canSend => (tak?.active ?? false) || (mesh?.active ?? false);

  File? _file(String name) =>
      rootDir == null ? null : File('${rootDir!.path}/$name');

  Future<void> init() async {
    final f = _file('casualties.json');
    if (f != null && await f.exists()) {
      try {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        for (final c in (j['casualties'] as List<dynamic>? ?? const [])) {
          final m = c as Map<String, dynamic>;
          _own.add(
            OwnCasualty(
              id: m['id'] as String,
              seq: (m['seq'] as num).toInt(),
              mist: mistFromJson(m['mist'] as Map<String, dynamic>),
              createdMs: (m['created'] as num).toInt(),
              lat: (m['lat'] as num?)?.toDouble(),
              lon: (m['lon'] as num?)?.toDouble(),
              sentMs: (m['sent'] as num?)?.toInt(),
            ),
          );
        }
        if (j['request'] case final Map<String, dynamic> r) {
          _request = nineLineFromJson(r);
          _requestSentMs = (j['requestSent'] as num?)?.toInt();
        }
      } on FormatException {
        // 損壞時從空白開始。
      } on TypeError {
        // 同上。
      }
    }
    final s = _file('settings.json');
    if (s != null && await s.exists()) {
      try {
        _settings = CasualtySettings.fromJson(
          jsonDecode(await s.readAsString()) as Map<String, dynamic>,
        );
      } on FormatException {
        // 用預設值。
      } on TypeError {
        // 同上。
      }
    }
    for (final h in [?tak, ?mesh]) {
      // 啟動前已有的訊息也解析（例如聊天紀錄）。
      h.addListener(_scan);
    }
    _scan();
    notifyListeners();
  }

  @override
  void dispose() {
    for (final h in [?tak, ?mesh]) {
      h.removeListener(_scan);
    }
    super.dispose();
  }

  Future<void> _save() {
    final f = _file('casualties.json');
    if (f == null) return Future.value();
    final data = jsonEncode({
      'casualties': [
        for (final c in _own)
          {
            'id': c.id,
            'seq': c.seq,
            'mist': mistToJson(c.mist),
            'created': c.createdMs,
            'lat': ?c.lat,
            'lon': ?c.lon,
            'sent': ?c.sentMs,
          },
      ],
      if (_request case final r?) 'request': nineLineToJson(r),
      'requestSent': ?_requestSentMs,
    });
    return _saving = _saving.then((_) async {
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(data);
      await tmp.rename(f.path);
    });
  }

  Future<void> saveSettings(CasualtySettings s) async {
    _settings = s;
    notifyListeners();
    final f = _file('settings.json');
    if (f == null) return;
    final data = jsonEncode(s.toJson());
    // 依序寫入，打字很快時也不會讓舊值蓋掉新值。
    await (_settingsSaving = _settingsSaving.then((_) async {
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(data);
      await tmp.rename(f.path);
    }));
  }

  int _now() => _clock().toUtc().millisecondsSinceEpoch;

  /// 送出端時區（分鐘）。
  int get _offsetMinutes => _settings.zulu ? 0 : _localOffset().inMinutes;

  /// 現在的軍用時間（止血帶時間等）。
  MilTimeDto nowTime() => bridge.time(_now(), _offsetMinutes);

  static MistDto emptyMist() => const MistDto(
    seq: 0,
    total: 0,
    mechanisms: [],
    injuries: [],
    vitals: VitalsDto(),
    treatments: [],
    remarks: '',
    update: false,
  );

  String _newId() => List.generate(
    8,
    (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  /// 新增一位傷患（位置為自己或地圖上點的位置）。
  Future<OwnCasualty> add({double? lat, double? lon}) async {
    final c = OwnCasualty(
      id: _newId(),
      seq: _own.fold(0, (a, c) => max(a, c.seq)) + 1,
      mist: emptyMist(),
      createdMs: _now(),
      lat: lat,
      lon: lon,
    );
    _own.add(c);
    notifyListeners();
    await _save();
    return c;
  }

  Future<void> save(String id, MistDto mist) async {
    final c = byId(id);
    if (c == null) return;
    c.mist = mist;
    notifyListeners();
    await _save();
  }

  Future<void> remove(String id) async {
    _own.removeWhere((c) => c.id == id);
    notifyListeners();
    await _save();
  }

  MistDto _withSeq(MistDto m, int seq, int total, bool update) => MistDto(
    seq: seq,
    total: total,
    precedence: m.precedence,
    transport: m.transport,
    mechanisms: m.mechanisms,
    injuries: m.injuries,
    vitals: m.vitals,
    treatments: m.treatments,
    remarks: m.remarks,
    update: update,
  );

  /// 經 TAK Server（多行文字）與 Mesh（精簡格式）送出一位傷患的 MIST。
  /// 序號依後送等級排序；送過的以 `UPD` 送出。
  Future<CasualtySendResult> sendMist(String id) async {
    final c = byId(id);
    if (c == null || !c.ready) return CasualtySendResult.incomplete;
    final mist = _withSeq(
      c.mist,
      c.seq,
      _own.fold(0, (a, x) => max(a, x.seq)),
      c.sentMs != null,
    );
    final r = _send(
      () => [bridge.mistText(mist)],
      () => bridge.mistCompact(mist),
    );
    if (r == CasualtySendResult.sent) {
      c.sentMs = _now();
      notifyListeners();
      await _save();
    }
    return r;
  }

  CasualtySendResult _send(
    List<String> Function() takText,
    List<String> Function() meshText,
  ) {
    var sent = false;
    var tooLong = false;
    if (tak case final t? when t.active) {
      for (final s in takText()) {
        sent = t.sendChat(s) || sent;
      }
    }
    if (mesh case final m? when m.active) {
      List<String>? parts;
      try {
        parts = meshText();
      } catch (_) {
        tooLong = true;
      }
      for (final s in parts ?? const <String>[]) {
        sent = m.sendChat(s) || sent;
      }
    }
    if (sent) return CasualtySendResult.sent;
    if (tooLong) return CasualtySendResult.tooLong;
    return CasualtySendResult.noLink;
  }

  /// 9-Line 草稿：第 3、5 行由傷患清單計算，第 2 行帶設定的頻率與呼號，
  /// 第 8 行預設全部為 A；已有請求時沿用其內容與建立時間。
  NineLineDto draftNineLine({String? location}) {
    final by = List<int>.filled(5, 0);
    var litter = 0;
    var amb = 0;
    for (final c in _own) {
      if (c.mist.precedence case final p?) by[p.index]++;
      switch (c.mist.transport) {
        case TransportDto.litter:
          litter++;
        case TransportDto.ambulatory:
          amb++;
        case null:
      }
    }
    final r = _request;
    final total = by.fold(0, (a, b) => a + b);
    // 第 8 行人數合計要等於第 3 行；人數變了就改回全部為 A。
    final nat = r?.nationality;
    final natOk = nat != null && nat.fold(0, (a, b) => a + b) == total;
    return NineLineDto(
      time: r?.time ?? nowTime(),
      update: false,
      location: location ?? r?.location,
      frequency:
          r?.frequency ??
          (_settings.frequency.isEmpty ? null : _settings.frequency),
      callsign:
          r?.callsign ??
          (_settings.callsign.isEmpty ? null : _settings.callsign),
      byPrecedence: Uint16List.fromList(by),
      equipment: r?.equipment ?? '',
      litter: litter,
      ambulatory: amb,
      security: r?.security,
      marking: r?.marking,
      nationality: natOk ? nat : Uint16List.fromList([total, 0, 0, 0, 0]),
      line9: r?.line9,
    );
  }

  /// 送出 9-Line。`firstFive` 只送第 1–5 行（之後以更新補送 6–9 行）。
  Future<CasualtySendResult> sendNineLine(
    NineLineDto n, {
    bool firstFive = false,
  }) async {
    final sameRequest =
        _request != null && _request!.time == n.time && _requestSentMs != null;
    // 已送過完整內容時，「先送 1–5 行」不能把 6–9 行清掉。
    final blank = firstFive && !sameRequest;
    final out = NineLineDto(
      time: n.time,
      update: sameRequest,
      location: n.location,
      frequency: n.frequency,
      callsign: n.callsign,
      byPrecedence: n.byPrecedence,
      equipment: n.equipment,
      litter: n.litter,
      ambulatory: n.ambulatory,
      security: blank ? null : n.security,
      marking: blank ? null : n.marking,
      nationality: blank ? Uint16List(5) : n.nationality,
      line9: blank ? null : n.line9,
    );
    final r = _send(
      () => [bridge.nineLineText(out)],
      () => [bridge.nineLineCompact(out)],
    );
    if (r == CasualtySendResult.sent) {
      // 本機保留完整內容（含未送出的 6–9 行），下次補送。
      _request = n;
      _requestSentMs = _now();
      notifyListeners();
      await _save();
    }
    return r;
  }

  /// 撤回已送出的 9-Line。
  Future<CasualtySendResult> cancelNineLine() async {
    final r = _request;
    if (r == null) return CasualtySendResult.incomplete;
    final text = bridge.cancelText(r.time);
    final res = _send(() => [text], () => [text]);
    if (res == CasualtySendResult.sent) {
      _request = null;
      _requestSentMs = null;
      notifyListeners();
      await _save();
    }
    return res;
  }

  /// 清掉 9-Line（不送出），例如任務結束。
  Future<void> clearRequest() async {
    _request = null;
    _requestSentMs = null;
    notifyListeners();
    await _save();
  }

  static String _timeKey(MilTimeDto t) => '${t.minutes}${t.zone}';

  void _scan() {
    var changed = false;
    for (final h in [?tak, ?mesh]) {
      for (final m in h.messages) {
        if (!_seen.add(m.messageId)) continue;
        if (m.senderUid == h.uid) continue;
        final first = m.text.trimLeft();
        if (!first.startsWith('MIST ') && !first.startsWith('9L ')) continue;
        CasualtyReportDto? r;
        try {
          r = bridge.parse(m.text);
        } catch (_) {
          // 解析失敗只略過這則，原文仍在聊天。
          continue;
        }
        if (r == null) continue;
        changed = _accept(m, r, compact: h == mesh) || changed;
      }
    }
    if (changed) notifyListeners();
  }

  /// 新收到的是否取代已有的同一份回報：較新的取代；TAK 完整版與 Mesh 精簡版
  /// 時間相近（同一次送出）時保留完整版。
  static bool _replaces(ReceivedReport? old, int ts, bool compact) {
    if (old == null) return true;
    final near = (ts - old.receivedMs).abs() < 60 * 1000;
    if (near && old.compact != compact) return !compact;
    return ts >= old.receivedMs;
  }

  bool _accept(ChatDto m, CasualtyReportDto r, {required bool compact}) {
    if (r.cancel case final t?) {
      return _received.remove('9L|${m.senderUid}|${_timeKey(t)}') != null;
    }
    if (r.nineLine case final n?) {
      final key = '9L|${m.senderUid}|${_timeKey(n.time)}';
      if (!_replaces(_received[key], m.timestampMs, compact)) return false;
      _received[key] = ReceivedReport(
        key: key,
        senderUid: m.senderUid,
        callsign: m.senderCallsign,
        receivedMs: m.timestampMs,
        raw: m.text,
        nineLine: n,
        compact: compact,
      );
      return true;
    }
    var mist = r.mist;
    if (mist == null) return false;
    var raw = m.text;
    final key = 'MIST|${m.senderUid}|${mist.seq}';
    if (mist.part_ case final part?) {
      final pending = _pendingParts.remove(key);
      final fresh =
          pending != null &&
          (m.timestampMs - pending.$3).abs() < _partWindowMs &&
          pending.$1.part_ != part;
      if (!fresh) {
        _pendingParts[key] = (mist, m.text, m.timestampMs);
        return false;
      }
      final (a, b) = part == 'b' ? (pending.$1, mist) : (mist, pending.$1);
      raw = part == 'b'
          ? '${pending.$2}\n${m.text}'
          : '${m.text}\n${pending.$2}';
      try {
        mist = bridge.mergeParts(a, b);
      } catch (_) {
        return false;
      }
    }
    if (!_replaces(_received[key], m.timestampMs, compact)) return false;
    _received[key] = ReceivedReport(
      key: key,
      senderUid: m.senderUid,
      callsign: m.senderCallsign,
      receivedMs: m.timestampMs,
      raw: raw,
      mist: mist,
      compact: compact,
    );
    return true;
  }
}
