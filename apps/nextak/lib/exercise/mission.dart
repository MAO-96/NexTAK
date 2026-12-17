import 'dart:convert';

import '../src/rust/api/exercise.dart';

/// 任務模式（ADR-028）：裁判建立的目標。印成實體 QR code，隊員找到後掃描取得。
class MissionObjective {
  const MissionObjective({
    required this.id,
    required this.name,
    required this.points,
    required this.token,
    required this.signature,
  });

  final String id;
  final String name;
  final int points;

  /// 目標代碼（只印在 QR code 上）。
  final String token;

  /// 裁判對目標內容的簽章。
  final String signature;

  static const qrPrefix = 'nextak-obj:';

  /// 印在目標上的 QR code 內容。
  String toQr(String exerciseId) =>
      '$qrPrefix$exerciseId:$id:${encodeName(name)}:$points:$token:$signature';

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'points': points,
    'token': token,
    'signature': signature,
  };

  static MissionObjective? fromJson(Object? j) {
    if (j is! Map) return null;
    final id = j['id'], name = j['name'], points = j['points'];
    final token = j['token'], sig = j['signature'];
    if (id is! String ||
        name is! String ||
        points is! int ||
        token is! String ||
        sig is! String) {
      return null;
    }
    return MissionObjective(
      id: id,
      name: name,
      points: points,
      token: token,
      signature: sig,
    );
  }

  /// 名稱在網路上的長度上限（UTF-8 位元組；編碼後不超過 40 字，Mesh 封包放得下）。
  static const maxNameBytes = 30;

  /// 截到 [maxNameBytes] 以內（不切斷字元）。
  static String clampName(String name) {
    var s = name.trim();
    while (utf8.encode(s).length > maxNameBytes) {
      s = String.fromCharCodes(s.runes.toList()..removeLast());
    }
    return s;
  }

  static String encodeName(String name) =>
      base64Url.encode(utf8.encode(clampName(name))).replaceAll('=', '');

  static String? decodeName(String? b64) {
    if (b64 == null || b64.isEmpty) return null;
    try {
      return utf8.decode(base64Url.decode(base64Url.normalize(b64)));
    } catch (_) {
      return null;
    }
  }

  /// 解析 QR code，轉成要驗證與送出的取得事件（掃描者、時間由呼叫者填）。
  static ExerciseEventDto? parseQr(String text) {
    final s = text.trim();
    if (!s.startsWith(qrPrefix)) return null;
    final p = s.substring(qrPrefix.length).split(':');
    if (p.length != 6 || p.any((v) => v.isEmpty)) return null;
    final points = int.tryParse(p[3]);
    if (points == null || points < 1 || points > 999) return null;
    if (decodeName(p[2]) == null) return null;
    return ExerciseEventDto(
      exerciseId: p[0],
      action: ExerciseActionDto.claim,
      targetUid: p[1],
      actorUid: '',
      token: p[4],
      atS: 0,
      signature: p[5],
      name: p[2],
      points: points,
    );
  }
}

/// 某個目標被誰在什麼時候取得。
class MissionClaim {
  const MissionClaim({
    required this.objectiveId,
    required this.name,
    required this.points,
    required this.actorUid,
    required this.atS,
    required this.late,
  });

  final String objectiveId;
  final String name;
  final int points;
  final String actorUid;
  final int atS;

  /// 在任務時間外取得（不計分）。
  final bool late;

  DateTime get at =>
      DateTime.fromMillisecondsSinceEpoch(atS * 1000, isUtc: true);
}

/// 掃描任務目標的結果。
enum ClaimScanResult {
  claimed,
  notJoined,
  invalid,
  otherExercise,
  forged,
  notAlive,
  notStarted,
  ended,
  alreadyTaken,
}
