import 'dart:async';
import 'dart:typed_data';

import 'package:nextak/tak/location_source.dart';
import 'package:nextak/tak/tak_bridge.dart';

/// 不載入原生函式庫的假 TAK 閘道：記錄送出的資料，事件由測試注入。
class FakeTakBridge implements TakBridge {
  StreamController<TakEventDto>? events;
  TakConnectDto? lastConfig;
  final positions = <PositionDto>[];
  final chats = <ChatDto>[];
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

  @override
  Future<void> disconnect() async {
    await events?.close();
  }

  @override
  bool sendPosition(PositionDto position) {
    positions.add(position);
    return true;
  }

  @override
  bool sendChat(ChatDto message, {double? lat, double? lon}) {
    chats.add(message);
    return true;
  }

  void emit(TakEventDto e) => events!.add(e);
}

TakEventDto ev(
  TakEventKind kind, {
  String? code,
  BigInt? retryInMs,
  String? version,
  PositionDto? position,
  bool isContact = false,
  String? uid,
  ChatDto? message,
}) => TakEventDto(
  kind: kind,
  code: code,
  retryInMs: retryInMs,
  version: version,
  position: position,
  isContact: isContact,
  cotType: position == null ? null : 'a-f-G-U-C',
  uid: uid,
  message: message,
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
