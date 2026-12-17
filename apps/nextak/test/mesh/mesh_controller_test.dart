import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/chat/chat_hub.dart';
import 'package:nextak/mesh/mesh_bridge.dart';
import 'package:nextak/mesh/mesh_controller.dart';
import 'package:nextak/mesh/mesh_link.dart';
import 'package:nextak/mesh/mesh_settings.dart';
import 'package:nextak/src/rust/api/core.dart' show MapMarkerDto, PositionDto;
import 'package:nextak/src/rust/api/route.dart' show SharedRouteDto;
import 'package:nextak/src/rust/api/emergency.dart' show EmergencyAlertDto;
import 'package:nextak/src/rust/api/exercise.dart' show ExerciseEventDto;
import 'package:nextak/src/rust/api/shape.dart' show MapShapeDto;
import 'package:nextak/tak/location_source.dart';

import '../tak/fake_tak.dart' show FakeLocation;

/// 假 BLE：寫入的封包記錄下來，讀取依序回傳預先放入的資料。
class FakeLink implements MeshLink {
  final written = <Uint8List>[];
  final reads = <Uint8List>[];
  final _data = StreamController<void>.broadcast();
  final _lost = StreamController<void>.broadcast();
  String? connectedTo;
  Object? connectError;

  @override
  Stream<void> get dataAvailable => _data.stream;
  @override
  Stream<void> get lost => _lost.stream;

  void loseConnection() => _lost.add(null);

  @override
  Future<void> ensureReady() async {}
  @override
  Stream<MeshRadioDevice> scan() => const Stream.empty();
  @override
  Future<void> stopScan() async {}
  @override
  Future<void> connect(String deviceId) async {
    if (connectError != null) throw connectError!;
    connectedTo = deviceId;
  }

  @override
  Future<void> disconnect() async => connectedTo = null;
  @override
  Future<Uint8List> read() async =>
      reads.isEmpty ? Uint8List(0) : reads.removeAt(0);
  @override
  Future<void> write(Uint8List data) async => written.add(data);
}

/// 假協定：每個讀到的封包第一個位元組對應一組事件。
class FakeMeshBridge implements MeshBridge {
  final scripted = <int, List<MeshEventDto>>{};
  final positions = <PositionDto>[];
  final chats = <ChatDto>[];
  String? joined;
  bool joinedAdd = false;
  MeshRadioDto radioValue = const MeshRadioDto(
    nodeNum: 1,
    longName: 'ALPHA',
    shortName: 'ALP',
    firmware: '2.8.1',
    region: 'UNSET',
    modemPreset: 'LONG_FAST',
    primaryChannel: '',
    publicKey: true,
    takVersion: 2,
    deviceRole: 'CLIENT',
    ready: true,
  );

  @override
  bool get supported => true;
  @override
  Uint8List open(MeshSelfDto me, int seed) => Uint8List.fromList([0xA0]);
  @override
  Uint8List restart() => Uint8List.fromList([0xA1]);
  @override
  Uint8List? close() => Uint8List.fromList([0xA2]);
  @override
  void setSelf(MeshSelfDto me) => self = me;
  @override
  Future<List<MeshEventDto>> handle(Uint8List bytes, int nowMs) async =>
      scripted[bytes.first] ?? const [];
  @override
  MeshRadioDto? radio() => radioValue;
  @override
  List<MeshNodeDto> nodes() => const [];
  @override
  Uint8List? heartbeat() => Uint8List.fromList([0xA3]);
  @override
  Future<List<Uint8List>> positionPackets(PositionDto position) async {
    positions.add(position);
    return [
      Uint8List.fromList([0xB0]),
    ];
  }

  @override
  Future<List<Uint8List>> chatPackets(
    ChatDto message, {
    double? lat,
    double? lon,
  }) async {
    chats.add(message);
    return [
      Uint8List.fromList([0xB1]),
    ];
  }

  @override
  MeshChannelUrlDto parseChannelUrl(String url) => url.contains('#')
      ? const MeshChannelUrlDto(
          channels: [MeshChannelDto(name: 'TEAM', publicKey: false)],
          add: false,
        )
      : throw Exception('MESH_CHANNEL_URL_INVALID: x');
  @override
  Future<List<Uint8List>> joinPackets(String url, {required bool add}) async {
    joined = url;
    joinedAdd = add;
    return [
      Uint8List.fromList([0xC0]),
    ];
  }

  @override
  Future<List<Uint8List>> regionPackets(String region) async {
    radioValue = MeshRadioDto(
      nodeNum: 1,
      longName: 'ALPHA',
      shortName: 'ALP',
      firmware: '2.8.1',
      region: region,
      modemPreset: 'LONG_FAST',
      primaryChannel: '',
      publicKey: true,
      takVersion: 2,
      deviceRole: 'CLIENT',
      ready: true,
    );
    return [
      Uint8List.fromList([0xC1]),
    ];
  }

  final roles = <String>[];
  MeshSelfDto? self;

  @override
  Future<List<Uint8List>> rolePackets(String role) async {
    roles.add(role);
    return [
      Uint8List.fromList([0xC3]),
    ];
  }

  @override
  Future<List<Uint8List>> ownerPackets(String l, String s) async => [
    Uint8List.fromList([0xC2]),
  ];
  @override
  String? channelUrl() => 'https://meshtastic.org/e/#x';
  @override
  List<String> regions() => const ['TW', 'US'];

  /// 送出的回條：(原訊息 id, 是否已讀)。
  final receipts = <(String, bool)>[];

  @override
  Future<List<Uint8List>> receiptPackets(
    ChatDto original, {
    required bool read,
  }) async {
    receipts.add((original.messageId, read));
    return [
      Uint8List.fromList([0xB5]),
    ];
  }

  final sharedRoutes = <SharedRouteDto>[];
  final deletedRoutes = <String>[];

  @override
  Future<List<Uint8List>> routePackets(SharedRouteDto route) async {
    sharedRoutes.add(route);
    return [
      Uint8List.fromList([0xA0]),
    ];
  }

  @override
  Future<List<Uint8List>> deleteRoutePackets(String uid) async {
    deletedRoutes.add(uid);
    return [
      Uint8List.fromList([0xA1]),
    ];
  }

  final emergencies = <EmergencyAlertDto>[];

  @override
  Future<List<Uint8List>> emergencyPackets(EmergencyAlertDto alert) async {
    emergencies.add(alert);
    return [
      Uint8List.fromList([0xE1]),
    ];
  }

  final exercises = <ExerciseEventDto>[];

  @override
  Future<List<Uint8List>> exercisePackets(ExerciseEventDto event) async {
    exercises.add(event);
    return [
      Uint8List.fromList([0xE0]),
    ];
  }

  final sharedMarkers = <MapMarkerDto>[];
  final deletedMarkers = <(String, String)>[];

  @override
  Future<List<Uint8List>> markerPackets(MapMarkerDto marker) async {
    sharedMarkers.add(marker);
    return [
      Uint8List.fromList([0xB0]),
    ];
  }

  final sharedShapes = <MapShapeDto>[];

  @override
  Future<List<Uint8List>> shapePackets(MapShapeDto shape) async {
    sharedShapes.add(shape);
    return [
      Uint8List.fromList([0xB2]),
    ];
  }

  @override
  Future<List<Uint8List>> deleteMarkerPackets(
    String uid,
    String cotType,
  ) async {
    deletedMarkers.add((uid, cotType));
    return [
      Uint8List.fromList([0xB1]),
    ];
  }
}

MeshEventDto _ev(
  MeshEventKind kind, {
  PositionDto? position,
  bool isContact = false,
  ChatDto? message,
  bool nativeText = false,
  String? uid,
  String? cotType,
}) => MeshEventDto(
  kind: kind,
  position: position,
  isContact: isContact,
  cotType: cotType ?? (position == null ? null : 'a-f-G-U-C'),
  message: message,
  nativeText: nativeText,
  uid: uid,
);

void main() {
  late FakeLink link;
  late FakeMeshBridge bridge;
  late FakeLocation location;
  late MeshController c;
  late MeshSettingsStore store;
  final now = DateTime.utc(2026, 12, 15, 12);

  setUp(() async {
    link = FakeLink();
    bridge = FakeMeshBridge();
    location = FakeLocation();
    store = MeshSettingsStore(
      rootDir: Directory.systemTemp.createTempSync('nextak-mesh'),
    );
    c = MeshController(
      bridge: bridge,
      link: link,
      location: location,
      settingsStore: store,
      identity: () async =>
          const MeshIdentity(uid: 'NEXTAK-0000000000000001', callsign: 'ALPHA'),
      clock: () => now,
    );
    await c.init();
    bridge.scripted[0x01] = [
      _ev(MeshEventKind.radioChanged),
      _ev(MeshEventKind.ready),
    ];
  });

  Future<void> connectReady() async {
    link.reads.add(Uint8List.fromList([0x01]));
    await c.connect(
      const MeshRadioDevice(id: 'AA:BB', name: 'Meshtastic_1234'),
    );
    await pumpEventQueue();
  }

  test('連線：寫入握手封包、讀到完成後就緒，記住電台', () async {
    await connectReady();
    expect(link.connectedTo, 'AA:BB');
    expect(link.written.first, [0xA0]);
    expect(c.status, MeshStatus.ready);
    expect(c.active, isTrue);
    expect(c.needsRegion, isTrue);
    expect((await store.load())!.autoConnect, isTrue);

    await c.disconnect();
    expect(link.written.last, [0xA2], reason: '告知電台斷線');
    expect(c.status, MeshStatus.idle);
    expect((await store.load())!.autoConnect, isFalse);
  });

  test('電台角色：寫入前先帶入目前隊伍；廣播間隔會保存並在重開後沿用', () async {
    await connectReady();
    await c.setDeviceRole('TAK');
    expect(bridge.roles, ['TAK']);
    expect(bridge.self?.uid, 'NEXTAK-0000000000000001');
    expect(link.written.last, [0xC3]);

    expect(c.reportInterval, MeshController.defaultReportInterval);
    await c.setReportInterval(const Duration(minutes: 5));
    expect(c.reportInterval, const Duration(minutes: 5));
    expect(await store.loadReportSeconds(), 300);

    final again = MeshController(
      bridge: bridge,
      link: link,
      location: location,
      settingsStore: store,
      identity: () async =>
          const MeshIdentity(uid: 'NEXTAK-0000000000000001', callsign: 'ALPHA'),
    );
    await again.init();
    expect(again.reportInterval, const Duration(minutes: 5));
  });

  test('連線失敗回報 BLE 錯誤碼', () async {
    link.connectError = Exception('BLE_CONNECT_FAILED: busy');
    await c.connect(const MeshRadioDevice(id: 'AA:BB', name: 'x'));
    expect(c.status, MeshStatus.idle);
    expect(c.errorCode, 'BLE_CONNECT_FAILED');
  });

  test('第一次定位就送出位置；收到的單位與聊天進入清單', () async {
    await connectReady();
    location.fixesController.add(const LocationFix(lat: 25.03, lon: 121.56));
    await pumpEventQueue();
    expect(bridge.positions.single.uid, 'NEXTAK-0000000000000001');
    expect(bridge.positions.single.callsign, 'ALPHA');
    expect(link.written, contains(equals([0xB0])));

    final ms = now.millisecondsSinceEpoch;
    bridge.scripted[0x02] = [
      _ev(
        MeshEventKind.unit,
        isContact: true,
        position: PositionDto(
          uid: 'ANDROID-1',
          callsign: 'BRAVO',
          lat: 25.0,
          lon: 121.5,
          timestampMs: ms,
          staleMs: ms + 600000,
        ),
      ),
      _ev(
        MeshEventKind.chat,
        message: ChatDto(
          messageId: 'm1',
          senderUid: 'ANDROID-1',
          senderCallsign: 'BRAVO',
          text: 'hi',
          timestampMs: ms,
        ),
      ),
    ];
    link.reads.add(Uint8List.fromList([0x02]));
    link.reads.add(Uint8List.fromList([0x02])); // 重複的聊天只算一次
    await c.setRegion('TW'); // 寫入後會讀取
    expect(c.radio!.region, 'TW');
    expect(c.units.single.callsign, 'BRAVO');
    expect(c.directPeers, {'ANDROID-1': 'BRAVO'});
    expect(c.messages, hasLength(1));
    expect(c.unread(null), 1);
  });

  test('聊天：送出、超過長度回報錯誤', () async {
    await connectReady();
    expect(c.sendChat('到達', toUid: 'ANDROID-1', toCallsign: 'BRAVO'), isTrue);
    await pumpEventQueue();
    expect(bridge.chats.single.toUid, 'ANDROID-1');
    expect(link.written, contains(equals([0xB1])));
    expect(c.sendChat('字' * 80), isFalse);
    expect(c.errorCode, 'MESH_TOO_LARGE');
  });

  test('私訊回條：只回已讀、一般文字不回、收到回條更新狀態', () async {
    await connectReady();
    final ms = now.millisecondsSinceEpoch;
    ChatDto dm(String id) => ChatDto(
      messageId: id,
      senderUid: 'ANDROID-1',
      senderCallsign: 'BRAVO',
      toUid: 'NEXTAK-0000000000000001',
      toCallsign: 'ALPHA',
      text: 'hi',
      timestampMs: ms,
    );
    expect(c.sendChat('到達', toUid: 'ANDROID-1', toCallsign: 'BRAVO'), isTrue);
    final mine = bridge.chats.single.messageId;
    bridge.scripted[0x03] = [
      _ev(MeshEventKind.chat, message: dm('tak1')),
      _ev(MeshEventKind.chat, message: dm('native1'), nativeText: true),
      _ev(MeshEventKind.chatReceipt, uid: mine, cotType: 'b-t-f-r'),
    ];
    link.reads.add(Uint8List.fromList([0x03]));
    await c.setRegion('TW');
    await pumpEventQueue();
    expect(bridge.receipts, isEmpty, reason: 'LoRa 不回送達回條');
    expect(c.receiptOf(mine), ReceiptState.read);

    c.markRead('ANDROID-1');
    await pumpEventQueue();
    expect(bridge.receipts, [('tak1', true)]);
    expect(link.written, contains(equals([0xB5])));
  });

  test('加入頻道：解析錯誤丟出錯誤碼，正確時寫入', () async {
    await connectReady();
    expect(
      () => c.parseChannelUrl('bad'),
      throwsA(
        predicate((e) => meshErrorCode(e!) == 'MESH_CHANNEL_URL_INVALID'),
      ),
    );
    expect(
      c.parseChannelUrl('https://meshtastic.org/e/#x').channels,
      hasLength(1),
    );
    await c.joinChannel('https://meshtastic.org/e/#x', add: true);
    expect(bridge.joined, 'https://meshtastic.org/e/#x');
    expect(bridge.joinedAdd, isTrue);
    expect(link.written, contains(equals([0xC0])));
  });

  test('連線中斷時進入重連狀態', () async {
    await connectReady();
    link.loseConnection();
    await pumpEventQueue();
    expect(c.status, MeshStatus.reconnecting);
    expect(c.errorCode, 'BLE_CONNECTION_LOST');
    expect(c.active, isFalse);
    await c.disconnect();
  });

  test('合併聊天：同一則訊息經兩個來源送出只顯示一次', () async {
    await connectReady();
    final other = MeshController(
      bridge: FakeMeshBridge()..scripted[0x01] = bridge.scripted[0x01]!,
      link: FakeLink()..reads.add(Uint8List.fromList([0x01])),
      location: FakeLocation(),
      settingsStore: MeshSettingsStore(
        rootDir: Directory.systemTemp.createTempSync('nextak-mesh2'),
      ),
      identity: () async =>
          const MeshIdentity(uid: 'NEXTAK-0000000000000001', callsign: 'ALPHA'),
      clock: () => now,
    );
    await other.connect(const MeshRadioDevice(id: 'CC', name: 'y'));
    await pumpEventQueue();
    final hub = CombinedChat([c, other]);
    expect(hub.active, isTrue);
    expect(hub.sendChat('集合'), isTrue);
    expect(c.messages.single.messageId, other.messages.single.messageId);
    expect(hub.messages, hasLength(1));
    expect(hub.conversation(null), hasLength(1));
    hub.dispose();
    await other.disconnect();
  });
}
