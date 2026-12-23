import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import '../chat/chat_hub.dart' show newMessageId;
import '../l10n/app_localizations.dart';
import '../src/rust/api/core.dart' show MapMarkerDto;
import '../src/rust/api/emergency.dart' show EmergencyAlertDto;
import '../src/rust/api/exercise.dart' show ExerciseEventDto;
import '../src/rust/api/route.dart' show SharedRouteDto;
import '../src/rust/api/shape.dart' show MapShapeDto;
import '../tak/tak_bridge.dart';

/// 示範場：不連線，由手機自己產生隊友位置與對話，讓人先熟悉操作。
///
/// 送出的內容只在這裡處理，不會離開手機。
class DemoSession implements TakBridge {
  DemoSession({required this.strings, this.fallback = (25.034, 121.5645)});

  final AppLocalizations Function() strings;

  /// 沒有定位時隊友出現的位置。
  final (double, double) fallback;

  static const _me = 'NXR-demo-0';
  static const _names = ['ALPHA', 'BRAVO', 'CHARLIE'];
  static const _colors = ['Cyan', 'Cyan', 'Yellow'];

  StreamController<TakEventDto>? _out;
  Timer? _timer;
  (double, double)? _center;
  int _step = 0;

  static String _uid(int i) => 'NXR-demo$i-0';
  int get _now => DateTime.now().toUtc().millisecondsSinceEpoch;

  void _emit(TakEventDto e) {
    final out = _out;
    if (out != null && !out.isClosed) out.add(e);
  }

  @override
  Stream<TakEventDto> connectRoom(
    String url,
    String credential, {
    String? key,
  }) {
    final t = strings();
    _out = StreamController<TakEventDto>();
    _step = 0;
    _emit(
      TakEventDto(
        kind: TakEventKind.room,
        isContact: false,
        room: RoomStatusDto(
          name: t.demoSession,
          state: 'active',
          organizer: false,
          uid: _me,
          callsign: credential,
          reset: true,
          host: false,
          session: true,
        ),
      ),
    );
    _emit(
      TakEventDto(
        kind: TakEventKind.roomMembers,
        isContact: false,
        members: [
          for (var i = 0; i < _names.length; i++)
            RoomMemberDto(
              id: 'demo$i',
              uid: _uid(i),
              name: _names[i],
              organizer: false,
              host: i == 0,
              online: true,
            ),
        ],
      ),
    );
    _say(0, t.demoHello);
    // 先等幾秒讓定位有機會就緒，隊友才會出現在附近。
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _tick());
    return _out!.stream;
  }

  void _tick() {
    final t = strings();
    final (lat, lon) = _center ??= fallback;
    _step++;
    final now = _now;
    for (var i = 0; i < _names.length; i++) {
      final a = _step / 12 + i * 2 * pi / _names.length;
      final r = 0.0008 + i * 0.0004;
      _emit(
        TakEventDto(
          kind: TakEventKind.unit,
          isContact: true,
          cotType: 'a-f-G-U-C',
          team: _colors[i],
          role: i == 0 ? 'Team Lead' : 'Team Member',
          position: PositionDto(
            uid: _uid(i),
            callsign: _names[i],
            lat: lat + r * sin(a),
            lon: lon + r * cos(a) / max(0.2, cos(lat * pi / 180)),
            accuracyM: 5,
            battery: 90 - i * 20,
            timestampMs: now,
            staleMs: now + 60000,
          ),
        ),
      );
    }
    if (_step == 3) {
      _emit(
        TakEventDto(
          kind: TakEventKind.unit,
          isContact: false,
          cotType: 'b-m-p-s-m',
          position: PositionDto(
            uid: 'demo-marker',
            callsign: t.demoMarker,
            lat: lat + 0.001,
            lon: lon,
            timestampMs: now,
            staleMs: now + 3600000,
          ),
        ),
      );
      _say(1, t.demoMarkerPlaced);
    }
  }

  void _say(int who, String text, {ChatDto? reply}) => _emit(
    TakEventDto(
      kind: TakEventKind.chat,
      isContact: false,
      message: ChatDto(
        messageId: newMessageId(),
        senderUid: _uid(who),
        senderCallsign: _names[who],
        toUid: reply?.toUid == null ? null : _me,
        groupId: reply?.groupId,
        groupName: reply?.groupName,
        groupMembers: reply?.groupMembers,
        text: text,
        timestampMs: _now,
      ),
    ),
  );

  @override
  bool sendChat(ChatDto message, {double? lat, double? lon}) {
    _emit(
      TakEventDto(
        kind: TakEventKind.chatSent,
        isContact: false,
        uid: message.messageId,
        ok: true,
      ),
    );
    final who = max(
      0,
      [for (var i = 0; i < _names.length; i++) _uid(i)]
          .indexOf(message.toUid ?? ''),
    );
    Timer(const Duration(seconds: 2), () {
      _emit(
        TakEventDto(
          kind: TakEventKind.chatSignal,
          isContact: false,
          ok: false,
          signal: ChatSignalDto(
            id: newMessageId(),
            senderUid: _uid(who),
            json: jsonEncode({
              'react': {'id': message.messageId, 'emoji': '👍'},
            }),
            timestampMs: _now,
          ),
        ),
      );
      _say(who, strings().demoReply, reply: message);
    });
    return true;
  }

  @override
  bool sendPosition(PositionDto position, String team, String role) {
    _center ??= (position.lat, position.lon);
    return true;
  }

  @override
  Future<void> disconnect() async {
    _timer?.cancel();
    await _out?.close();
  }

  @override
  bool sendSignal(ChatSignalDto signal) => true;
  @override
  bool sendReceipt(
    ChatDto original, {
    required bool read,
    double? lat,
    double? lon,
  }) => true;
  @override
  bool sendRoute(SharedRouteDto route) => true;
  @override
  bool deleteRoute(String uid) => true;
  @override
  bool sendMarker(MapMarkerDto marker) => true;
  @override
  bool deleteMarker(String uid, String cotType) => true;
  @override
  bool sendShape(MapShapeDto shape) => true;
  @override
  bool sendExercise(ExerciseEventDto event) => true;
  // 求救不可假裝已送出。
  @override
  bool sendEmergency(EmergencyAlertDto alert) => false;

  // 示範場不會用到 TAK Server 的設定與連線。
  @override
  Stream<TakEventDto> connect(TakConnectDto config) =>
      throw UnsupportedError('demo');
  @override
  Future<TakPackageDto> readPackage(String path) =>
      throw UnsupportedError('demo');
  @override
  Future<String> inspectIdentity(Uint8List p12, String password) =>
      throw UnsupportedError('demo');
  @override
  Future<int> inspectCa(Uint8List ca, String password) =>
      throw UnsupportedError('demo');
}
