import 'dart:async';
import 'dart:typed_data';

import 'package:universal_ble/universal_ble.dart';

/// 掃描到的電台。
class MeshRadioDevice {
  const MeshRadioDevice({required this.id, required this.name, this.rssi});

  final String id;
  final String name;
  final int? rssi;
}

/// 與電台之間的位元組通道（BLE；之後加 USB 序列與 TCP）。只送收位元組與連線狀態，不解析內容
/// （AGENTS.md §7）。
abstract class MeshLink {
  /// 取得藍牙權限並確認藍牙已開啟；失敗時丟出含 `BLE_*` 錯誤碼的例外。
  Future<void> ensureReady();

  /// 掃描 Meshtastic 電台，直到 [stopScan]。
  Stream<MeshRadioDevice> scan();
  Future<void> stopScan();

  /// 連線並訂閱通知；失敗時丟出含 `BLE_*` 錯誤碼的例外。
  Future<void> connect(String deviceId);
  Future<void> disconnect();

  /// 電台通知有新資料可讀。
  Stream<void> get dataAvailable;

  /// 連線中斷（非 [disconnect] 造成）。
  Stream<void> get lost;

  /// 讀一個 FromRadio；沒有資料時回傳空陣列。
  Future<Uint8List> read();

  /// 寫入一個 ToRadio。
  Future<void> write(Uint8List data);
}

/// Meshtastic BLE 服務（公開 Client API）。
class MeshtasticBle {
  static const service = '6ba1b218-15a8-461f-9fa8-5dcae273eafd';
  static const toRadio = 'f75c76d2-129e-4dad-a1dd-7866124401e7';
  static const fromRadio = '2c55e69e-4993-11ed-b878-0242ac120002';
  static const fromNum = 'ed9da18c-a800-4f66-a670-aa7547e34453';
}

/// universal_ble 實作。
class BleMeshLink implements MeshLink {
  String? _device;
  bool _closing = false;
  StreamSubscription<Uint8List>? _notify;
  StreamSubscription<bool>? _conn;
  final _data = StreamController<void>.broadcast();
  final _lost = StreamController<void>.broadcast();

  @override
  Stream<void> get dataAvailable => _data.stream;

  @override
  Stream<void> get lost => _lost.stream;

  @override
  Future<void> ensureReady() async {
    try {
      await UniversalBle.requestPermissions();
    } catch (e) {
      throw Exception('BLE_PERMISSION_DENIED: $e');
    }
    final state = await UniversalBle.getBluetoothAvailabilityState();
    if (state == AvailabilityState.unsupported) {
      throw Exception('BLE_UNSUPPORTED: $state');
    }
    if (state == AvailabilityState.unauthorized) {
      throw Exception('BLE_PERMISSION_DENIED: $state');
    }
    if (state != AvailabilityState.poweredOn) {
      throw Exception('BLE_OFF: $state');
    }
  }

  @override
  Stream<MeshRadioDevice> scan() {
    final seen = <String>{};
    final out = StreamController<MeshRadioDevice>();
    final sub = UniversalBle.scanStream.listen((d) {
      if (!seen.add(d.deviceId)) return;
      out.add(
        MeshRadioDevice(
          id: d.deviceId,
          name: d.name ?? d.rawName ?? d.deviceId,
          rssi: d.rssi,
        ),
      );
    });
    out.onCancel = () async {
      await sub.cancel();
      await stopScan();
    };
    unawaited(
      UniversalBle.startScan(
        scanFilter: ScanFilter(withServices: [MeshtasticBle.service]),
      ).catchError((Object e) {
        out.addError(Exception('BLE_SCAN_FAILED: $e'));
      }),
    );
    return out.stream;
  }

  @override
  Future<void> stopScan() async {
    try {
      await UniversalBle.stopScan();
    } catch (_) {
      // 已停止
    }
  }

  @override
  Future<void> connect(String deviceId) async {
    await disconnect();
    _closing = false;
    try {
      await UniversalBle.connect(
        deviceId,
        timeout: const Duration(seconds: 20),
      );
      await UniversalBle.discoverServices(deviceId);
      try {
        // Meshtastic 封包最大約 512 位元組，先要求較大的 MTU。
        await UniversalBle.requestMtu(deviceId, 512);
      } catch (_) {
        // 部分平台不支援，使用預設值。
      }
      _device = deviceId;
      _notify = UniversalBle.characteristicValueStream(
        deviceId,
        MeshtasticBle.fromNum,
      ).listen((_) => _data.add(null));
      await UniversalBle.subscribeNotifications(
        deviceId,
        MeshtasticBle.service,
        MeshtasticBle.fromNum,
      );
      _conn = UniversalBle.connectionStream(deviceId).listen((connected) {
        if (!connected && !_closing) _lost.add(null);
      });
    } catch (e) {
      await disconnect();
      throw Exception('BLE_CONNECT_FAILED: $e');
    }
  }

  @override
  Future<void> disconnect() async {
    _closing = true;
    await _notify?.cancel();
    await _conn?.cancel();
    _notify = null;
    _conn = null;
    final d = _device;
    _device = null;
    if (d != null) {
      try {
        await UniversalBle.disconnect(d);
      } catch (_) {
        // 已斷線
      }
    }
  }

  String get _id => _device ?? (throw Exception('BLE_NOT_CONNECTED'));

  @override
  Future<Uint8List> read() =>
      UniversalBle.read(_id, MeshtasticBle.service, MeshtasticBle.fromRadio);

  @override
  Future<void> write(Uint8List data) => UniversalBle.write(
    _id,
    MeshtasticBle.service,
    MeshtasticBle.toRadio,
    data,
  );
}
