import 'dart:typed_data';

import '../src/rust/api/core.dart' show MapMarkerDto, PositionDto;
import '../src/rust/api/mesh.dart' as rust;
import '../src/rust/api/route.dart' show SharedRouteDto;
import '../src/rust/api/emergency.dart' show EmergencyAlertDto;
import '../src/rust/api/exercise.dart' show ExerciseEventDto;
import '../src/rust/api/shape.dart' show MapShapeDto;
import '../src/rust/api/tak.dart' show ChatDto;

export '../src/rust/api/mesh.dart'
    show
        MeshChannelDto,
        MeshChannelUrlDto,
        MeshEventDto,
        MeshEventKind,
        MeshNodeDto,
        MeshRadioDto,
        MeshSelfDto;

/// UI 與 Rust Meshtastic 協定之間的介面。測試時可替換為假實作，不需載入原生函式庫。
abstract class MeshBridge {
  bool get supported;
  Uint8List open(rust.MeshSelfDto me, int seed);
  Uint8List restart();
  Uint8List? close();
  void setSelf(rust.MeshSelfDto me);
  Future<List<rust.MeshEventDto>> handle(Uint8List bytes, int nowMs);
  rust.MeshRadioDto? radio();
  List<rust.MeshNodeDto> nodes();
  Uint8List? heartbeat();
  Future<List<Uint8List>> positionPackets(PositionDto position);
  Future<List<Uint8List>> chatPackets(
    ChatDto message, {
    double? lat,
    double? lon,
  });
  Future<List<Uint8List>> receiptPackets(
    ChatDto original, {
    required bool read,
  });
  Future<List<Uint8List>> routePackets(SharedRouteDto route);
  Future<List<Uint8List>> deleteRoutePackets(String uid);
  Future<List<Uint8List>> markerPackets(MapMarkerDto marker);
  Future<List<Uint8List>> deleteMarkerPackets(String uid, String cotType);
  Future<List<Uint8List>> shapePackets(MapShapeDto shape);
  Future<List<Uint8List>> exercisePackets(ExerciseEventDto event);
  Future<List<Uint8List>> emergencyPackets(EmergencyAlertDto alert);
  rust.MeshChannelUrlDto parseChannelUrl(String url);
  Future<List<Uint8List>> joinPackets(String url, {required bool add});
  Future<List<Uint8List>> regionPackets(String region);
  Future<List<Uint8List>> rolePackets(String role);
  Future<List<Uint8List>> ownerPackets(String longName, String shortName);
  String? channelUrl();
  List<String> regions();
}

/// 透過 flutter_rust_bridge 呼叫 core/nextak-ffi。
class RustMeshBridge implements MeshBridge {
  const RustMeshBridge();

  @override
  bool get supported => rust.meshSupported();

  @override
  Uint8List open(rust.MeshSelfDto me, int seed) =>
      rust.meshOpen(me: me, seed: seed);

  @override
  Uint8List restart() => rust.meshRestart();

  @override
  Uint8List? close() => rust.meshClose();

  @override
  void setSelf(rust.MeshSelfDto me) => rust.meshSetSelf(me: me);

  @override
  Future<List<rust.MeshEventDto>> handle(Uint8List bytes, int nowMs) =>
      rust.meshHandle(bytes: bytes, nowMs: nowMs);

  @override
  rust.MeshRadioDto? radio() => rust.meshRadio();

  @override
  List<rust.MeshNodeDto> nodes() => rust.meshNodes();

  @override
  Uint8List? heartbeat() => rust.meshHeartbeat();

  @override
  Future<List<Uint8List>> positionPackets(PositionDto position) =>
      rust.meshPositionPackets(position: position);

  @override
  Future<List<Uint8List>> chatPackets(
    ChatDto message, {
    double? lat,
    double? lon,
  }) => rust.meshChatPackets(message: message, lat: lat, lon: lon);

  @override
  Future<List<Uint8List>> receiptPackets(
    ChatDto original, {
    required bool read,
  }) => rust.meshReceiptPackets(original: original, read: read);

  @override
  Future<List<Uint8List>> routePackets(SharedRouteDto route) =>
      rust.meshRoutePackets(route: route);

  @override
  Future<List<Uint8List>> deleteRoutePackets(String uid) =>
      rust.meshDeleteRoutePackets(uid: uid);

  @override
  Future<List<Uint8List>> markerPackets(MapMarkerDto marker) =>
      rust.meshMarkerPackets(marker: marker);

  @override
  Future<List<Uint8List>> emergencyPackets(EmergencyAlertDto alert) =>
      rust.meshEmergencyPackets(alert: alert);

  @override
  Future<List<Uint8List>> exercisePackets(ExerciseEventDto event) =>
      rust.meshExercisePackets(event: event);

  @override
  Future<List<Uint8List>> deleteMarkerPackets(String uid, String cotType) =>
      rust.meshDeleteMarkerPackets(uid: uid, cotType: cotType);

  @override
  Future<List<Uint8List>> shapePackets(MapShapeDto shape) =>
      rust.meshShapePackets(shape: shape);

  @override
  rust.MeshChannelUrlDto parseChannelUrl(String url) =>
      rust.meshParseChannelUrl(url: url);

  @override
  Future<List<Uint8List>> joinPackets(String url, {required bool add}) =>
      rust.meshJoinPackets(url: url, add: add);

  @override
  Future<List<Uint8List>> regionPackets(String region) =>
      rust.meshRegionPackets(region: region);

  @override
  Future<List<Uint8List>> rolePackets(String role) =>
      rust.meshRolePackets(role: role);

  @override
  Future<List<Uint8List>> ownerPackets(String longName, String shortName) =>
      rust.meshOwnerPackets(longName: longName, shortName: shortName);

  @override
  String? channelUrl() => rust.meshChannelUrl();

  @override
  List<String> regions() => rust.meshRegions();
}

/// 從例外訊息取出穩定錯誤碼（`MESH_*`、`BLE_*`）。
String? meshErrorCode(Object error) {
  final m = RegExp(r'(MESH|BLE)_[A-Z_]+').firstMatch(error.toString());
  return m?.group(0);
}
