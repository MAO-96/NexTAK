import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../src/rust/api/exercise.dart';
import 'mission.dart';

export 'mission.dart';

export '../src/rust/api/exercise.dart'
    show CasualtyStateDto, ExerciseActionDto, ExerciseEventDto, RefereeKeyDto;

/// 演練設定（ADR-025）。由裁判建立，以 QR code 分享給隊員；救援時間與倒地後的陣亡時間全場統一。
class ExerciseConfig {
  const ExerciseConfig({
    required this.id,
    required this.name,
    required this.reviveSeconds,
    required this.bleedOutSeconds,
    required this.refereeKey,
  });

  final String id;
  final String name;

  /// 救援者掃描後要多久才恢復行動。
  final int reviveSeconds;

  /// 倒地後多久沒被救援就判定陣亡；0 表示不限時。
  final int bleedOutSeconds;

  /// 裁判公鑰（base64url）。只有持有對應私鑰的裁判能判定倒地、陣亡、恢復。
  final String refereeKey;

  static const uriPrefix = 'nextak://exercise?';

  String toUri() =>
      '$uriPrefix${Uri(queryParameters: {'i': id, 'n': name, 'r': '$reviveSeconds', 'b': '$bleedOutSeconds', 'k': refereeKey}).query}';

  /// 解析加入演練的 QR code；格式不符時回傳 null。
  static ExerciseConfig? parse(String text) {
    final s = text.trim();
    if (!s.startsWith(uriPrefix)) return null;
    final q = Uri.splitQueryString(s.substring(uriPrefix.length));
    return fromJson({
      'id': q['i'],
      'name': q['n'] ?? '',
      'reviveSeconds': int.tryParse(q['r'] ?? ''),
      'bleedOutSeconds': int.tryParse(q['b'] ?? ''),
      'refereeKey': q['k'],
    });
  }

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'reviveSeconds': reviveSeconds,
    'bleedOutSeconds': bleedOutSeconds,
    'refereeKey': refereeKey,
  };

  static final _safe = RegExp(r'^[A-Za-z0-9_-]{1,96}$');

  static ExerciseConfig? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], key = j['refereeKey'];
    final revive = j['reviveSeconds'], bleed = j['bleedOutSeconds'];
    if (id is! String || !_safe.hasMatch(id)) return null;
    if (key is! String || !_safe.hasMatch(key)) return null;
    if (revive is! int || revive < 1 || revive > 3600) return null;
    if (bleed is! int || bleed < 0 || bleed > 24 * 3600) return null;
    return ExerciseConfig(
      id: id,
      name: j['name'] is String ? j['name'] as String : '',
      reviveSeconds: revive,
      bleedOutSeconds: bleed,
      refereeKey: key,
    );
  }
}

/// 傳送演練事件的管道（TAK Server、Mesh）。
abstract class ExerciseLink {
  bool get active;

  /// 連線狀態改變時通知（重新連上後重送自己的狀態）。
  Listenable get changes;
  Stream<ExerciseEventDto> get events;
  void send(ExerciseEventDto event);
}

/// 簽章功能（Rust 核心）。
abstract class ExerciseCrypto {
  RefereeKeyDto keygen();
  ExerciseEventDto sign(String privateKey, ExerciseEventDto event);
  bool verify(String publicKey, ExerciseEventDto event);

  /// 任務模式取得目標的證明（目標代碼、掃描者、時間）。
  String claimProof(String token, String actorUid, int atS);
}

class RustExerciseCrypto implements ExerciseCrypto {
  const RustExerciseCrypto();

  @override
  RefereeKeyDto keygen() => exerciseRefereeKeygen();

  @override
  ExerciseEventDto sign(String privateKey, ExerciseEventDto event) =>
      exerciseSign(privateKey: privateKey, event: event);

  @override
  bool verify(String publicKey, ExerciseEventDto event) =>
      exerciseVerify(publicKey: publicKey, event: event);

  @override
  String claimProof(String token, String actorUid, int atS) =>
      exerciseClaimProof(token: token, actorUid: actorUid, atS: atS);
}

/// 紀錄（給裁判事後檢查）。
class ExerciseLogEntry {
  const ExerciseLogEntry({
    required this.at,
    required this.action,
    required this.targetUid,
    required this.actorUid,
    this.state,
  });

  final DateTime at;
  final ExerciseActionDto action;
  final String targetUid;
  final String actorUid;
  final CasualtyStateDto? state;
}

/// 掃描救援 QR code 的結果。
enum ReviveScanResult {
  started,
  notJoined,
  invalid,
  otherExercise,
  self,
  notAlive,
}

/// 演練「倒地與救援」（ADR-025）：自己的狀態、隊友的狀態、裁判判定。
///
/// 規則：
/// - 自己或裁判可以標記倒地；倒地後顯示 QR code（每次倒地重新產生代碼），
///   隊友掃描後開始救援，經過統一的救援時間恢復行動。
/// - 倒地者不能自己恢復；設定了陣亡時間時，倒地超過時間（救援中不計）判定陣亡，
///   之後只有裁判能讓他恢復。
/// - 狀態存在本機，重開 App 不會清除；裁判事件以裁判私鑰簽章，其他人無法偽造。
class ExerciseController extends ChangeNotifier {
  ExerciseController({
    this.rootDir,
    required this.identity,
    required this.crypto,
    this.links = const [],
    DateTime Function()? clock,
    Random? random,
  }) : _clock = clock ?? DateTime.now,
       _random = random ?? Random.secure();

  /// 存檔資料夾；null 時不存檔（測試用）。
  final Directory? rootDir;

  /// 自己的 uid（與 TAK Server、Mesh 相同）。
  final Future<String> Function() identity;
  final ExerciseCrypto crypto;
  final List<ExerciseLink> links;
  final DateTime Function() _clock;
  final Random _random;

  static const reviveQrPrefix = 'nextak-revive:';

  /// 非存活狀態時，每隔多久重送一次自己的狀態。
  static const statusInterval = Duration(seconds: 60);

  /// 救援事件沒有得到回應時的重送間隔與次數。
  static const reviveRetry = Duration(seconds: 10);
  static const reviveTries = 3;
  static const maxLog = 200;

  ExerciseConfig? _config;
  String? _refereePrivateKey;
  String? _uid;
  CasualtyStateDto _state = CasualtyStateDto.alive;
  String? _token;
  DateTime? _bleedDeadline;
  DateTime? _reviveUntil;
  String? _rescuerUid;
  int _lastRefereeAt = 0;
  DateTime? _lastStatusSent;
  final Map<String, CasualtyStateDto> _others = {};
  final Map<String, int> _othersRefereeAt = {};
  final Map<String, ({String token, int tries, DateTime next})> _pending = {};
  final Map<String, DateTime> _rescuing = {};
  final List<ExerciseLogEntry> _log = [];
  final List<StreamSubscription<ExerciseEventDto>> _subs = [];
  final Map<ExerciseLink, bool> _wasUp = {};
  Timer? _timer;

  // 任務模式（ADR-028）。
  final List<MissionObjective> _objectives = [];
  DateTime? _missionStart;
  DateTime? _missionEnd;
  int _missionAt = 0;
  ExerciseEventDto? _missionEvent;
  DateTime? _lastMissionSent;

  /// 裁判確認的歸屬（目標 id → 得分者）。
  final Map<String, MissionClaim> _claims = {};

  /// 自己送出、還沒等到裁判確認的申請（目標 id → 申請與下次重送時間）。
  final Map<String, ({ExerciseEventDto e, DateTime next, DateTime until})>
  _pendingClaims = {};
  int _awardCursor = 0;
  bool _wasRunning = false;
  DateTime? _lastAwardSent;

  /// 申請沒有得到裁判確認時的重送間隔與期限。
  static const claimRetry = Duration(seconds: 15);
  static const claimRetryFor = Duration(minutes: 10);

  /// 裁判輪流重送已確認歸屬的間隔（每次一則，讓晚加入的人補齊得分）。
  static const awardResendInterval = Duration(seconds: 10);

  ExerciseConfig? get config => _config;
  bool get joined => _config != null;
  bool get isReferee => _refereePrivateKey != null;
  String? get uid => _uid;
  CasualtyStateDto get state => _state;
  DateTime? get bleedDeadline => _bleedDeadline;
  DateTime? get reviveUntil => _reviveUntil;
  String? get rescuerUid => _rescuerUid;

  /// 隊友的狀態（uid → 狀態）。
  Map<String, CasualtyStateDto> get others => Map.unmodifiable(_others);

  /// 我正在救援的隊友（uid → 預計恢復時間）。
  Map<String, DateTime> get rescuing => Map.unmodifiable(_rescuing);
  List<ExerciseLogEntry> get log => List.unmodifiable(_log.reversed);

  /// 裁判建立的任務目標（只有裁判裝置有）。
  List<MissionObjective> get objectives =>
      List.unmodifiable(_objectives.where((o) => !_removed.contains(o.id)));
  DateTime? get missionStart => _missionStart;
  DateTime? get missionEnd => _missionEnd;

  /// 任務進行中（已開始、尚未結束）。
  bool get missionRunning {
    final s = _missionStart, e = _missionEnd;
    if (s == null || e == null) return false;
    final now = _clock().toUtc();
    return !now.isBefore(s) && now.isBefore(e);
  }

  /// 等待裁判確認的目標 id。
  Set<String> get pendingClaims => _pendingClaims.keys.toSet();

  /// 裁判確認的目標歸屬，依時間排序。
  List<MissionClaim> get claims =>
      _claims.values.toList()..sort((a, b) => a.atS.compareTo(b.atS));

  /// 每個人的得分（只算裁判確認的）。
  Map<String, int> get scores {
    final m = <String, int>{};
    for (final c in _claims.values) {
      m[c.actorUid] = (m[c.actorUid] ?? 0) + c.points;
    }
    return m;
  }

  /// 倒地時給救援者掃描的內容；其他狀態為 null。
  String? get reviveQr => _state == CasualtyStateDto.downed && _token != null
      ? '$reviveQrPrefix${_config!.id}:$_uid:$_token'
      : null;

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/exercise.json');

  Future<void> init() async {
    _uid = await identity();
    for (final l in links) {
      _subs.add(l.events.listen(_onEvent));
      _wasUp[l] = l.active;
      l.changes.addListener(() => _onLinkChange(l));
    }
    try {
      final j = jsonDecode(await _file!.readAsString());
      if (j is Map) {
        _config = ExerciseConfig.fromJson(j['config']);
        if (_config != null) {
          final sk = j['refereePrivateKey'];
          _refereePrivateKey = sk is String && sk.isNotEmpty ? sk : null;
          _state = CasualtyStateDto.values.firstWhere(
            (s) => s.name == j['state'],
            orElse: () => CasualtyStateDto.alive,
          );
          _token = j['token'] as String?;
          _bleedDeadline = _time(j['bleedDeadline']);
          _reviveUntil = _time(j['reviveUntil']);
          _rescuerUid = j['rescuer'] as String?;
          _lastRefereeAt = j['lastRefereeAt'] is int
              ? j['lastRefereeAt'] as int
              : 0;
          _loadMission(j['mission']);
        }
      }
    } catch (_) {}
    if (_config != null) _startTimer();
    notifyListeners();
  }

  static DateTime? _time(Object? v) =>
      v is int ? DateTime.fromMillisecondsSinceEpoch(v, isUtc: true) : null;

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    final c = _config;
    if (c == null) {
      if (await f.exists()) await f.delete();
      return;
    }
    await f.parent.create(recursive: true);
    await f.writeAsString(
      jsonEncode({
        'config': c.toJson(),
        'refereePrivateKey': ?_refereePrivateKey,
        'state': _state.name,
        'token': ?_token,
        'bleedDeadline': ?_bleedDeadline?.millisecondsSinceEpoch,
        'reviveUntil': ?_reviveUntil?.millisecondsSinceEpoch,
        'rescuer': ?_rescuerUid,
        'lastRefereeAt': _lastRefereeAt,
        'mission': _missionJson(),
      }),
    );
  }

  String _hex(int bytes) => [
    for (var i = 0; i < bytes; i++)
      _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ].join();

  /// 建立演練，自己成為裁判。
  Future<ExerciseConfig> create({
    required String name,
    required Duration revive,
    required Duration bleedOut,
  }) async {
    final key = crypto.keygen();
    final c = ExerciseConfig(
      id: _hex(4),
      name: name.trim(),
      reviveSeconds: revive.inSeconds,
      bleedOutSeconds: bleedOut.inSeconds,
      refereeKey: key.publicKey,
    );
    await _enter(c, key.privateKey);
    return c;
  }

  /// 掃描加入演練的 QR code；格式不符時回傳 false。
  Future<bool> join(String text) async {
    final c = ExerciseConfig.parse(text);
    if (c == null) return false;
    if (_config?.id == c.id) return true;
    await _enter(c, null);
    return true;
  }

  Future<void> _enter(ExerciseConfig c, String? privateKey) async {
    _config = c;
    _refereePrivateKey = privateKey;
    _resetSelf();
    _lastRefereeAt = 0;
    _others.clear();
    _othersRefereeAt.clear();
    _pending.clear();
    _rescuing.clear();
    _log.clear();
    _clearMission();
    await _save();
    _startTimer();
    _sendStatus();
    notifyListeners();
  }

  /// 離開演練（清除狀態）。
  Future<void> leave() async {
    _timer?.cancel();
    _timer = null;
    _config = null;
    _refereePrivateKey = null;
    _resetSelf();
    _others.clear();
    _pending.clear();
    _rescuing.clear();
    _log.clear();
    _clearMission();
    await _save();
    notifyListeners();
  }

  void _resetSelf() {
    _state = CasualtyStateDto.alive;
    _token = null;
    _bleedDeadline = null;
    _reviveUntil = null;
    _rescuerUid = null;
  }

  /// 自己標記倒地。
  Future<void> markSelfDowned() async {
    if (_config == null || _state != CasualtyStateDto.alive) return;
    _goDown();
    await _changed();
  }

  void _goDown() {
    final c = _config!;
    _state = CasualtyStateDto.downed;
    _token = _hex(8);
    _reviveUntil = null;
    _rescuerUid = null;
    _bleedDeadline = c.bleedOutSeconds > 0
        ? _clock().toUtc().add(Duration(seconds: c.bleedOutSeconds))
        : null;
  }

  Future<void> _changed() async {
    _addLog(
      ExerciseActionDto.status,
      _uid ?? '',
      _uid ?? '',
      _state,
      _clock().toUtc(),
    );
    await _save();
    _sendStatus();
    notifyListeners();
  }

  /// 救援者掃描倒地隊友的 QR code。
  ReviveScanResult startRevive(String text) {
    final c = _config;
    if (c == null) return ReviveScanResult.notJoined;
    final s = text.trim();
    if (!s.startsWith(reviveQrPrefix)) return ReviveScanResult.invalid;
    final parts = s.substring(reviveQrPrefix.length).split(':');
    if (parts.length != 3 || parts.any((p) => p.isEmpty)) {
      return ReviveScanResult.invalid;
    }
    if (parts[0] != c.id) return ReviveScanResult.otherExercise;
    final target = parts[1], token = parts[2];
    if (target == _uid) return ReviveScanResult.self;
    if (_state != CasualtyStateDto.alive) return ReviveScanResult.notAlive;
    final now = _clock().toUtc();
    _pending[target] = (token: token, tries: 1, next: now.add(reviveRetry));
    _rescuing[target] = now.add(Duration(seconds: c.reviveSeconds));
    _sendRevive(target, token);
    notifyListeners();
    return ReviveScanResult.started;
  }

  void _sendRevive(String target, String token) {
    _send(
      ExerciseEventDto(
        exerciseId: _config!.id,
        action: ExerciseActionDto.revive,
        targetUid: target,
        actorUid: _uid ?? '',
        token: token,
        atS: _clock().toUtc().millisecondsSinceEpoch ~/ 1000,
      ),
    );
  }

  /// 裁判判定：倒地、陣亡或恢復。不是裁判時不做任何事。
  Future<void> referee(String targetUid, ExerciseActionDto action) async {
    final c = _config, sk = _refereePrivateKey;
    if (c == null || sk == null) return;
    if (action != ExerciseActionDto.down &&
        action != ExerciseActionDto.kia &&
        action != ExerciseActionDto.restore) {
      return;
    }
    var at = _clock().toUtc().millisecondsSinceEpoch ~/ 1000;
    // 同一秒內的第二個判定仍要比前一個新。
    at = max(at, (_othersRefereeAt[targetUid] ?? 0) + 1);
    final e = crypto.sign(
      sk,
      ExerciseEventDto(
        exerciseId: c.id,
        action: action,
        targetUid: targetUid,
        actorUid: _uid ?? '',
        atS: at,
      ),
    );
    _send(e);
    await _applyReferee(e);
  }

  void _send(ExerciseEventDto e) {
    for (final l in links) {
      if (l.active) l.send(e);
    }
  }

  void _sendStatus() {
    final c = _config, me = _uid;
    if (c == null || me == null) return;
    final now = _clock().toUtc();
    _lastStatusSent = now;
    _send(
      ExerciseEventDto(
        exerciseId: c.id,
        action: ExerciseActionDto.status,
        targetUid: me,
        actorUid: me,
        state: _state,
        atS: now.millisecondsSinceEpoch ~/ 1000,
      ),
    );
  }

  /// 自己的 uid 改變（進出房間、換陣營）後更新，並讓目前的隊友知道自己的狀態。
  Future<void> refreshIdentity() async {
    final me = await identity();
    if (me == _uid) return;
    _uid = me;
    if (_config != null) _sendStatus();
    notifyListeners();
  }

  void _onLinkChange(ExerciseLink l) {
    final up = l.active;
    final was = _wasUp[l] ?? false;
    _wasUp[l] = up;
    if (up && !was && _config != null && _uid != null) {
      _sendStatus();
      _resendMission(_clock().toUtc(), force: true);
    }
  }

  void _addLog(
    ExerciseActionDto action,
    String target,
    String actor,
    CasualtyStateDto? state,
    DateTime at,
  ) {
    _log.add(
      ExerciseLogEntry(
        at: at,
        action: action,
        targetUid: target,
        actorUid: actor,
        state: state,
      ),
    );
    if (_log.length > maxLog) _log.removeAt(0);
  }

  void _onEvent(ExerciseEventDto e) => unawaited(handle(e));

  /// 處理收到的演練事件（測試也直接呼叫）。
  Future<void> handle(ExerciseEventDto e) async {
    final c = _config;
    if (c == null || e.exerciseId != c.id) return;
    final now = _clock().toUtc();
    switch (e.action) {
      case ExerciseActionDto.status:
        if (e.targetUid != e.actorUid || e.targetUid == _uid) return;
        final s = e.state;
        if (s == null) return;
        _others[e.targetUid] = s;
        if (s != CasualtyStateDto.downed) _pending.remove(e.targetUid);
        if (s != CasualtyStateDto.reviving) _rescuing.remove(e.targetUid);
        _addLog(e.action, e.targetUid, e.actorUid, s, now);
        notifyListeners();
      case ExerciseActionDto.revive:
        _addLog(e.action, e.targetUid, e.actorUid, null, now);
        if (e.targetUid == _uid &&
            e.actorUid != _uid &&
            _state == CasualtyStateDto.downed &&
            e.token != null &&
            e.token == _token) {
          _state = CasualtyStateDto.reviving;
          _token = null;
          _rescuerUid = e.actorUid;
          _bleedDeadline = null;
          _reviveUntil = now.add(Duration(seconds: c.reviveSeconds));
          await _changed();
        } else {
          notifyListeners();
        }
      case ExerciseActionDto.down ||
          ExerciseActionDto.kia ||
          ExerciseActionDto.restore:
        if (!crypto.verify(c.refereeKey, e)) return;
        await _applyReferee(e);
      case ExerciseActionDto.mission:
        if (!crypto.verify(c.refereeKey, e)) return;
        await _applyMission(e);
      case ExerciseActionDto.claim:
        // 只有裁判處理申請。
        if (isReferee) await _refereeClaim(e);
      case ExerciseActionDto.award:
        if (!crypto.verify(c.refereeKey, e)) return;
        await _applyAward(e);
      case ExerciseActionDto.objective:
        if (!crypto.verify(c.refereeKey, e)) return;
        _applyName(e);
        await _save();
    }
  }

  Future<void> _applyReferee(ExerciseEventDto e) async {
    final now = _clock().toUtc();
    final last = e.targetUid == _uid
        ? _lastRefereeAt
        : _othersRefereeAt[e.targetUid] ?? 0;
    // 重送或舊的判定不再套用（防止重播）。
    if (e.atS <= last) return;
    _othersRefereeAt[e.targetUid] = e.atS;
    final next = switch (e.action) {
      ExerciseActionDto.down => CasualtyStateDto.downed,
      ExerciseActionDto.kia => CasualtyStateDto.kia,
      _ => CasualtyStateDto.alive,
    };
    _addLog(e.action, e.targetUid, e.actorUid, next, now);
    if (e.targetUid != _uid) {
      _others[e.targetUid] = next;
      notifyListeners();
      return;
    }
    _lastRefereeAt = e.atS;
    switch (next) {
      case CasualtyStateDto.downed:
        _goDown();
      case CasualtyStateDto.kia:
        _resetSelf();
        _state = CasualtyStateDto.kia;
      default:
        _resetSelf();
    }
    await _changed();
  }

  // ---- 任務模式（ADR-028） ----

  /// 裁判新增目標；回傳要印出的目標。不是裁判時回傳 null。
  Future<MissionObjective?> addObjective(String name, int points) async {
    final c = _config, sk = _refereePrivateKey;
    final n = MissionObjective.clampName(name);
    if (c == null || sk == null || n.isEmpty) return null;
    final p = points.clamp(1, 999);
    final id = 'o${_hex(3)}', token = _hex(6);
    final signed = crypto.sign(
      sk,
      ExerciseEventDto(
        exerciseId: c.id,
        action: ExerciseActionDto.claim,
        targetUid: id,
        actorUid: _uid ?? '',
        token: token,
        atS: 0,
        name: MissionObjective.encodeName(n),
        points: p,
      ),
    );
    final o = MissionObjective(
      id: id,
      name: n,
      points: p,
      token: token,
      signature: signed.signature!,
    );
    _objectives.add(o);
    await _save();
    notifyListeners();
    return o;
  }

  /// 裁判從清單移除目標（已印出的 QR code 仍然有效，裁判仍會確認）。
  Future<void> removeObjective(String id) async {
    _removed.add(id);
    await _save();
    notifyListeners();
  }

  /// 裁判開始任務（重新計分）；[limit] 為時限。
  Future<void> startMission(Duration limit) => _refereeMission(limit);

  /// 裁判提前結束任務。
  Future<void> endMission() => _refereeMission(Duration.zero);

  Future<void> _refereeMission(Duration limit) async {
    final c = _config, sk = _refereePrivateKey;
    if (c == null || sk == null) return;
    final at = max(
      _clock().toUtc().millisecondsSinceEpoch ~/ 1000,
      _missionAt + 1,
    );
    final e = crypto.sign(
      sk,
      ExerciseEventDto(
        exerciseId: c.id,
        action: ExerciseActionDto.mission,
        targetUid: c.id,
        actorUid: _uid ?? '',
        atS: at,
        deadlineS: at + limit.inSeconds,
      ),
    );
    _send(e);
    await _applyMission(e);
  }

  Future<void> _applyMission(ExerciseEventDto e) async {
    final d = e.deadlineS;
    if (d == null || e.atS <= _missionAt) return;
    _missionAt = e.atS;
    _missionEvent = e;
    final at = DateTime.fromMillisecondsSinceEpoch(e.atS * 1000, isUtc: true);
    final end = DateTime.fromMillisecondsSinceEpoch(d * 1000, isUtc: true);
    if (d > e.atS) {
      // 新的任務：重新計分。
      _missionStart = at;
      _missionEnd = end;
      // 晚加入者可能先收到本場的確認，只清掉本場開始前的。
      final startS = e.atS;
      _claims.removeWhere((_, c) => c.atS < startS);
      _awardEvents.removeWhere((_, a) => a.atS < startS);
      _nameEvents.removeWhere((id, _) => !_awardEvents.containsKey(id));
      _pendingClaims.removeWhere((_, p) => p.e.atS < startS);
    } else {
      // 提前結束：只會提早，不會延後原本的結束時間。
      _missionStart ??= at;
      final old = _missionEnd;
      _missionEnd = old != null && old.isBefore(end) ? old : end;
    }
    _addLog(e.action, e.targetUid, e.actorUid, null, _clock().toUtc());
    await _save();
    notifyListeners();
  }

  /// 掃描任務目標的 QR code：本機驗證後向裁判申請（自己是裁判時直接確認）。
  ClaimScanResult claimObjective(String text) {
    final c = _config, me = _uid;
    if (c == null || me == null) return ClaimScanResult.notJoined;
    final qr = MissionObjective.parseQr(text);
    if (qr == null) return ClaimScanResult.invalid;
    if (qr.exerciseId != c.id) return ClaimScanResult.otherExercise;
    if (!crypto.verify(c.refereeKey, qr)) return ClaimScanResult.forged;
    if (_state != CasualtyStateDto.alive) return ClaimScanResult.notAlive;
    final now = _clock().toUtc();
    final s = _missionStart, end = _missionEnd;
    if (s != null && now.isBefore(s)) return ClaimScanResult.notStarted;
    if (end != null && !now.isBefore(end)) return ClaimScanResult.ended;
    if (_claims.containsKey(qr.targetUid)) return ClaimScanResult.alreadyTaken;
    final at = now.millisecondsSinceEpoch ~/ 1000;
    final qrName = MissionObjective.decodeName(qr.name);
    if (qrName != null) _names[qr.targetUid] = qrName;
    if (isReferee) {
      unawaited(
        _award(qr.targetUid, qrName ?? qr.targetUid, qr.points ?? 1, me),
      );
      return ClaimScanResult.claimed;
    }
    final e = ExerciseEventDto(
      exerciseId: c.id,
      action: ExerciseActionDto.claim,
      targetUid: qr.targetUid,
      actorUid: me,
      token: crypto.claimProof(qr.token!, me, at),
      atS: at,
    );
    _pendingClaims[qr.targetUid] = (
      e: e,
      next: now.add(claimRetry),
      until: now.add(claimRetryFor),
    );
    _send(e);
    _addLog(e.action, e.targetUid, me, null, now);
    notifyListeners();
    return ClaimScanResult.sent;
  }

  /// 裁判處理申請：核對證明、任務時間（裁判時鐘）、申請者可行動、目標尚未歸屬。
  Future<void> _refereeClaim(ExerciseEventDto e) async {
    final o = _objectives.where((o) => o.id == e.targetUid).firstOrNull;
    final proof = e.token;
    if (o == null || proof == null) return;
    // 本場任務開始前（上一場）或時間在未來太多的申請不受理。
    final nowS = _clock().toUtc().millisecondsSinceEpoch ~/ 1000;
    final startS = _missionStart == null
        ? null
        : _missionStart!.millisecondsSinceEpoch ~/ 1000;
    if ((startS != null && e.atS < startS) || e.atS > nowS + 120) return;
    if (proof != crypto.claimProof(o.token, e.actorUid, e.atS)) return;
    // 已歸屬時重送確認（申請者可能沒收到）。
    final done = _claims[o.id];
    if (done != null) {
      _resendAward(o.id);
      return;
    }
    if (!missionRunning && _missionStart != null) return;
    final state = e.actorUid == _uid
        ? _state
        : _others[e.actorUid] ?? CasualtyStateDto.alive;
    if (state != CasualtyStateDto.alive) return;
    await _award(o.id, o.name, o.points, e.actorUid);
  }

  /// 裁判送出簽章的歸屬確認。
  Future<void> _award(String id, String name, int points, String winner) async {
    final c = _config, sk = _refereePrivateKey;
    if (c == null || sk == null || _claims.containsKey(id)) return;
    final e = crypto.sign(
      sk,
      ExerciseEventDto(
        exerciseId: c.id,
        action: ExerciseActionDto.award,
        targetUid: id,
        actorUid: _uid ?? '',
        token: winner,
        atS: _clock().toUtc().millisecondsSinceEpoch ~/ 1000,
        points: points,
      ),
    );
    // 名稱另外簽章公布（只公布已歸屬的目標，未找到的目標名稱不外流）。
    final n = crypto.sign(
      sk,
      ExerciseEventDto(
        exerciseId: c.id,
        action: ExerciseActionDto.objective,
        targetUid: id,
        actorUid: _uid ?? '',
        atS: e.atS,
        name: MissionObjective.encodeName(name),
        points: points,
      ),
    );
    _send(n);
    _send(e);
    _applyName(n);
    await _applyAward(e);
  }

  final Map<String, ExerciseEventDto> _awardEvents = {};
  final Map<String, ExerciseEventDto> _nameEvents = {};

  /// 已知的目標名稱（裁判簽章公布、自己的目標清單）。
  final Map<String, String> _names = {};
  final Set<String> _removed = {};

  String _nameOf(String id) =>
      _names[id] ??
      _objectives.where((o) => o.id == id).firstOrNull?.name ??
      id;

  void _applyName(ExerciseEventDto e) {
    final n = MissionObjective.decodeName(e.name);
    if (n == null) return;
    _names[e.targetUid] = n;
    _nameEvents[e.targetUid] = e;
    final c = _claims[e.targetUid];
    if (c != null) {
      _claims[e.targetUid] = MissionClaim(
        objectiveId: c.objectiveId,
        name: n,
        points: c.points,
        actorUid: c.actorUid,
        atS: c.atS,
      );
    }
    notifyListeners();
  }

  Future<void> _applyAward(ExerciseEventDto e) async {
    final winner = e.token;
    if (winner == null || _claims.containsKey(e.targetUid)) return;
    // 上一場任務的確認（在本場開始之前）不套用。
    final s = _missionStart;
    if (s != null && e.atS < s.millisecondsSinceEpoch ~/ 1000) return;
    _claims[e.targetUid] = MissionClaim(
      objectiveId: e.targetUid,
      name: _nameOf(e.targetUid),
      points: e.points ?? 1,
      actorUid: winner,
      atS: e.atS,
    );
    _awardEvents[e.targetUid] = e;
    _pendingClaims.remove(e.targetUid);
    _addLog(e.action, e.targetUid, winner, null, _clock().toUtc());
    await _save();
    notifyListeners();
  }

  void _resendAward(String id) {
    final n = _nameEvents[id];
    if (n != null) _send(n);
    final e = _awardEvents[id];
    if (e != null) _send(e);
  }

  /// 重送：裁判的任務時間（每 60 秒）與歸屬確認（每 10 秒輪流一則）；自己的申請（每 15 秒）。
  void _resendMission(DateTime now, {bool force = false}) {
    final m = _missionEvent;
    if (isReferee &&
        m != null &&
        (force ||
            _lastMissionSent == null ||
            now.difference(_lastMissionSent!) >= statusInterval)) {
      _lastMissionSent = now;
      _send(m);
    }
    if (isReferee &&
        _awardEvents.isNotEmpty &&
        (force ||
            _lastAwardSent == null ||
            now.difference(_lastAwardSent!) >= awardResendInterval)) {
      _lastAwardSent = now;
      final list = [..._nameEvents.values, ..._awardEvents.values];
      if (force) {
        list.forEach(_send);
      } else {
        _send(list[_awardCursor++ % list.length]);
      }
    }
    for (final entry in _pendingClaims.entries.toList()) {
      final p = entry.value;
      if (!now.isBefore(p.until) || (_missionEnd != null && !missionRunning)) {
        _pendingClaims.remove(entry.key);
        notifyListeners();
        continue;
      }
      if (!force && now.isBefore(p.next)) continue;
      _pendingClaims[entry.key] = (
        e: p.e,
        next: now.add(claimRetry),
        until: p.until,
      );
      _send(p.e);
    }
  }

  void _clearMission() {
    _objectives.clear();
    _missionStart = null;
    _missionEnd = null;
    _missionAt = 0;
    _missionEvent = null;
    _claims.clear();
    _awardEvents.clear();
    _nameEvents.clear();
    _names.clear();
    _removed.clear();
    _pendingClaims.clear();
  }

  Map<String, Object?> _missionJson() => {
    'objectives': [for (final o in _objectives) o.toJson()],
    'start': _missionStart?.millisecondsSinceEpoch,
    'end': _missionEnd?.millisecondsSinceEpoch,
    'at': _missionAt,
    'event': _missionEvent == null ? null : _eventJson(_missionEvent!),
    'awards': [for (final e in _awardEvents.values) _eventJson(e)],
    'nameEvents': [for (final e in _nameEvents.values) _eventJson(e)],
    'names': _names,
    'removed': _removed.toList(),
  };

  static Map<String, Object?> _eventJson(ExerciseEventDto e) => {
    'i': e.exerciseId,
    'a': e.action.name,
    't': e.targetUid,
    'f': e.actorUid,
    'k': e.token,
    'w': e.atS,
    'g': e.signature,
    'n': e.name,
    'p': e.points,
    'd': e.deadlineS,
  };

  static ExerciseEventDto? _eventFrom(Object? j) {
    if (j is! Map) return null;
    final action = ExerciseActionDto.values
        .where((a) => a.name == j['a'])
        .firstOrNull;
    if (action == null ||
        j['i'] is! String ||
        j['t'] is! String ||
        j['f'] is! String ||
        j['w'] is! int) {
      return null;
    }
    return ExerciseEventDto(
      exerciseId: j['i'] as String,
      action: action,
      targetUid: j['t'] as String,
      actorUid: j['f'] as String,
      token: j['k'] as String?,
      atS: j['w'] as int,
      signature: j['g'] as String?,
      name: j['n'] as String?,
      points: j['p'] as int?,
      deadlineS: j['d'] as int?,
    );
  }

  void _loadMission(Object? j) {
    if (j is! Map) return;
    for (final o in (j['objectives'] as List?) ?? const []) {
      final v = MissionObjective.fromJson(o);
      if (v != null) _objectives.add(v);
    }
    _missionStart = _time(j['start']);
    _missionEnd = _time(j['end']);
    _missionAt = j['at'] is int ? j['at'] as int : 0;
    _missionEvent = _eventFrom(j['event']);
    final names = j['names'];
    if (names is Map) {
      for (final e in names.entries) {
        if (e.key is String && e.value is String) {
          _names[e.key as String] = e.value as String;
        }
      }
    }
    for (final r in (j['removed'] as List?) ?? const []) {
      if (r is String) _removed.add(r);
    }
    for (final n in (j['nameEvents'] as List?) ?? const []) {
      final e = _eventFrom(n);
      if (e != null) _nameEvents[e.targetUid] = e;
    }
    for (final a in (j['awards'] as List?) ?? const []) {
      final e = _eventFrom(a);
      final winner = e?.token;
      if (e == null || winner == null) continue;
      _awardEvents[e.targetUid] = e;
      _claims[e.targetUid] = MissionClaim(
        objectiveId: e.targetUid,
        name: _nameOf(e.targetUid),
        points: e.points ?? 1,
        actorUid: winner,
        atS: e.atS,
      );
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  /// 每秒檢查：陣亡時間、救援完成、重送（測試也直接呼叫）。
  Future<void> tick() async {
    if (_config == null) return;
    final now = _clock().toUtc();
    if (_state == CasualtyStateDto.downed &&
        _bleedDeadline != null &&
        !now.isBefore(_bleedDeadline!)) {
      _resetSelf();
      _state = CasualtyStateDto.kia;
      await _changed();
    } else if (_state == CasualtyStateDto.reviving &&
        _reviveUntil != null &&
        !now.isBefore(_reviveUntil!)) {
      _resetSelf();
      await _changed();
    }
    for (final entry in _pending.entries.toList()) {
      final p = entry.value;
      if (now.isBefore(p.next)) continue;
      if (p.tries >= reviveTries) {
        _pending.remove(entry.key);
        continue;
      }
      _pending[entry.key] = (
        token: p.token,
        tries: p.tries + 1,
        next: now.add(reviveRetry),
      );
      _sendRevive(entry.key, p.token);
    }
    final ended = _rescuing.entries
        .where((r) => !now.isBefore(r.value))
        .map((r) => r.key)
        .toList();
    for (final u in ended) {
      _rescuing.remove(u);
    }
    if (ended.isNotEmpty) notifyListeners();
    _resendMission(now);
    final running = missionRunning;
    if (running != _wasRunning) {
      _wasRunning = running;
      notifyListeners();
    }
    if (_state != CasualtyStateDto.alive &&
        (_lastStatusSent == null ||
            now.difference(_lastStatusSent!) >= statusInterval)) {
      _sendStatus();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final s in _subs) {
      unawaited(s.cancel());
    }
    super.dispose();
  }
}
