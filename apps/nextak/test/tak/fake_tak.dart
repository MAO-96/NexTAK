import 'dart:async';
import 'dart:typed_data';

import 'package:nextak/tak/location_source.dart';
import 'package:nextak/src/rust/api/core.dart' show MapMarkerDto;
import 'package:nextak/src/rust/api/route.dart' show SharedRouteDto;
import 'package:nextak/src/rust/api/emergency.dart' show EmergencyAlertDto;
import 'package:nextak/src/rust/api/exercise.dart' show ExerciseEventDto;
import 'package:nextak/src/rust/api/shape.dart' show MapShapeDto;
import 'package:nextak/tak/tak_bridge.dart';

/// 不載入原生函式庫的假 TAK 閘道：記錄送出的資料，事件由測試注入。
class FakeTakBridge implements TakBridge {
  StreamController<TakEventDto>? events;
  TakConnectDto? lastConfig;
  final positions = <PositionDto>[];
  final groups = <(String, String)>[];
  final chats = <ChatDto>[];
  final routes = <SharedRouteDto>[];
  final deletedRoutes = <String>[];
  final markers = <MapMarkerDto>[];
  final deletedMarkers = <(String, String)>[];
  TakPackageDto? package;

  /// 正確的憑證密碼。
  String password = 'atakatak';

  @override
  Future<TakPackageDto> readPackage(String path) async =>
      package ?? (throw Exception('TAK_PACKAGE_INVALID: x'));

  @override
  Future<String> inspectIdentity(Uint8List p12, String password) async {
    if (password != this.password) {
      throw Exception('TLS_CLIENT_CERT_UNREADABLE: bad');
    }
    return 'CN=test-user';
  }

  @override
  Future<int> inspectCa(Uint8List ca, String password) async {
    if (password != this.password) throw Exception('TLS_CA_UNREADABLE: bad');
    return 1;
  }

  @override
  Stream<TakEventDto> connect(TakConnectDto config) {
    lastConfig = config;
    events = StreamController<TakEventDto>();
    return events!.stream;
  }

  /// 最近一次連線房間的網址與入場資格。
  (String, String)? lastRoom;
  String? lastRoomKey;

  final signals = <ChatSignalDto>[];

  @override
  bool sendSignal(ChatSignalDto signal) {
    signals.add(signal);
    return true;
  }

  @override
  Stream<TakEventDto> connectRoom(
    String url,
    String credential, {
    String? key,
  }) {
    lastRoom = (url, credential);
    lastRoomKey = key;
    events = StreamController<TakEventDto>();
    return events!.stream;
  }

  @override
  Future<void> disconnect() async {
    await events?.close();
  }

  @override
  bool sendPosition(PositionDto position, String team, String role) {
    positions.add(position);
    groups.add((team, role));
    return true;
  }

  @override
  bool sendChat(ChatDto message, {double? lat, double? lon}) {
    chats.add(message);
    return true;
  }

  /// 送出的回條：(原訊息 id, 是否已讀)。
  final receipts = <(String, bool)>[];

  @override
  bool sendReceipt(
    ChatDto original, {
    required bool read,
    double? lat,
    double? lon,
  }) {
    receipts.add((original.messageId, read));
    return true;
  }

  void emit(TakEventDto e) => events!.add(e);

  @override
  bool sendRoute(SharedRouteDto route) {
    routes.add(route);
    return events != null;
  }

  @override
  bool deleteRoute(String uid) {
    deletedRoutes.add(uid);
    return events != null;
  }

  @override
  bool sendMarker(MapMarkerDto marker) {
    markers.add(marker);
    return events != null;
  }

  final shapes = <MapShapeDto>[];

  @override
  bool sendShape(MapShapeDto shape) {
    shapes.add(shape);
    return events != null;
  }

  @override
  bool deleteMarker(String uid, String cotType) {
    deletedMarkers.add((uid, cotType));
    return events != null;
  }

  final emergencies = <EmergencyAlertDto>[];

  @override
  bool sendEmergency(EmergencyAlertDto alert) {
    emergencies.add(alert);
    return events != null;
  }

  final exercises = <ExerciseEventDto>[];

  @override
  bool sendExercise(ExerciseEventDto event) {
    exercises.add(event);
    return events != null;
  }
}

TakEventDto ev(
  TakEventKind kind, {
  String? code,
  BigInt? retryInMs,
  String? version,
  PositionDto? position,
  bool isContact = false,
  String? team,
  String? role,
  String? remarks,
  String? uid,
  ChatDto? message,
  SharedRouteDto? route,
  String? cotType,
}) => TakEventDto(
  kind: kind,
  code: code,
  retryInMs: retryInMs,
  version: version,
  position: position,
  isContact: isContact,
  cotType: cotType ?? (position == null ? null : 'a-f-G-U-C'),
  team: team,
  role: role,
  remarks: remarks,
  uid: uid,
  message: message,
  route: route,
);

class FakeLocation implements LocationSource {
  FakeLocation({this.access = LocationAccess.granted});

  LocationAccess access;
  final fixesController = StreamController<LocationFix>.broadcast();

  @override
  Future<LocationAccess> ensureAccess() async => access;

  @override
  Stream<LocationFix> fixes() => fixesController.stream;
}
