import 'dart:typed_data';

import '../src/rust/api/core.dart' show MapMarkerDto, PositionDto;
import '../src/rust/api/route.dart' show SharedRouteDto;
import '../src/rust/api/emergency.dart' show EmergencyAlertDto;
import '../src/rust/api/exercise.dart' show ExerciseEventDto;
import '../src/rust/api/shape.dart' show MapShapeDto;
import '../src/rust/api/tak.dart' as rust;

export '../src/rust/api/core.dart' show PositionDto;
export '../src/rust/api/tak.dart'
    show
        ChatDto,
        ChatSignalDto,
        JoinRequestDto,
        RoomMemberDto,
        RoomStatusDto,
        TakConnectDto,
        TakEventDto,
        TakEventKind,
        TakPackageDto;

/// UI 與 Rust TAK 閘道之間的介面。測試時可替換為假實作，不需載入原生函式庫。
abstract class TakBridge {
  Future<rust.TakPackageDto> readPackage(String path);

  /// 回傳憑證主體（例如 `CN=user1`）。密碼錯誤時丟出含 `TLS_*` 錯誤碼的例外。
  Future<String> inspectIdentity(Uint8List p12, String password);

  /// 回傳 CA 憑證數量。
  Future<int> inspectCa(Uint8List ca, String password);

  /// 開始連線；事件串流直到 [disconnect]。
  Stream<rust.TakEventDto> connect(rust.TakConnectDto config);

  /// 以入場資格連線 NexTAK 房間，取代目前的 TAK Server 連線；收發方式相同。
  /// [key] 為自助場次的端對端金鑰。
  Stream<rust.TakEventDto> connectRoom(
    String url,
    String credential, {
    String? key,
  });

  /// 送出表情、置頂等聊天附屬動作（只用於房間）。
  bool sendSignal(rust.ChatSignalDto signal);

  Future<void> disconnect();

  /// [team]、[role] 為自己的隊伍顏色與職務（TAK 名稱）。
  bool sendPosition(PositionDto position, String team, String role);
  bool sendChat(rust.ChatDto message, {double? lat, double? lon});

  /// 對收到的私訊回送達或已讀回條（斷線時排隊）；沒有連線設定時回傳 false。
  bool sendReceipt(
    rust.ChatDto original, {
    required bool read,
    double? lat,
    double? lon,
  });

  /// 分享（或更新）路線；沒有連線設定時回傳 false。
  bool sendRoute(SharedRouteDto route);

  /// 要求所有用戶端移除路線。
  bool deleteRoute(String uid);

  /// 分享（或更新）自己放的標記。
  bool sendMarker(MapMarkerDto marker);

  /// 要求所有用戶端移除自己放的標記或圖形。
  bool deleteMarker(String uid, String cotType);

  /// 分享（或更新）自己畫的圖形（ROADMAP 1.14）。
  bool sendShape(MapShapeDto shape);

  /// 送出演練事件（ADR-025）。
  bool sendExercise(ExerciseEventDto event);

  /// 發出或取消緊急警報（ADR-027）。
  bool sendEmergency(EmergencyAlertDto alert);
}

/// 透過 flutter_rust_bridge 呼叫 core/nextak-ffi。
class RustTakBridge implements TakBridge {
  const RustTakBridge();

  @override
  Future<rust.TakPackageDto> readPackage(String path) =>
      rust.takReadPackage(path: path);

  @override
  Future<String> inspectIdentity(Uint8List p12, String password) =>
      rust.takInspectIdentity(p12: p12, password: password);

  @override
  Future<int> inspectCa(Uint8List ca, String password) =>
      rust.takInspectCa(ca: ca, password: password);

  @override
  Stream<rust.TakEventDto> connect(rust.TakConnectDto config) =>
      rust.takConnect(config: config);

  @override
  Stream<rust.TakEventDto> connectRoom(
    String url,
    String credential, {
    String? key,
  }) => rust.roomConnect(url: url, credential: credential, key: key);

  @override
  bool sendSignal(rust.ChatSignalDto signal) =>
      rust.takSendSignal(signal: signal);

  @override
  Future<void> disconnect() => rust.takDisconnect();

  @override
  bool sendPosition(PositionDto position, String team, String role) =>
      rust.takSendPosition(position: position, team: team, role: role);

  @override
  bool sendChat(rust.ChatDto message, {double? lat, double? lon}) =>
      rust.takSendChat(message: message, lat: lat, lon: lon);

  @override
  bool sendReceipt(
    rust.ChatDto original, {
    required bool read,
    double? lat,
    double? lon,
  }) => rust.takSendReceipt(original: original, read: read, lat: lat, lon: lon);

  @override
  bool sendRoute(SharedRouteDto route) => rust.takSendRoute(route: route);

  @override
  bool deleteRoute(String uid) => rust.takDeleteRoute(uid: uid);

  @override
  bool sendMarker(MapMarkerDto marker) => rust.takSendMarker(marker: marker);

  @override
  bool sendEmergency(EmergencyAlertDto alert) =>
      rust.takSendEmergency(alert: alert);

  @override
  bool sendExercise(ExerciseEventDto event) =>
      rust.takSendExercise(event: event);

  @override
  bool deleteMarker(String uid, String cotType) =>
      rust.takDeleteMarker(uid: uid, cotType: cotType);

  @override
  bool sendShape(MapShapeDto shape) => rust.takSendShape(shape: shape);
}

/// 從例外訊息取出穩定錯誤碼（`TAK_*`、`TLS_*`、`NET_*`）。
String? takErrorCode(Object error) {
  final m = RegExp(r'(TAK|TLS|NET)_[A-Z_]+').firstMatch(error.toString());
  return m?.group(0);
}
