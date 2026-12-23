import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 加入場次前要確認的項目。
enum ReadinessItem { location, precise, gps, notifications, battery, powerSave }

/// 手機狀態：加入前檢查、電量與分享。不支援的平台回報「沒有問題」。
abstract class DeviceStatus {
  /// 需要處理的項目；空的表示都準備好了。
  Future<List<ReadinessItem>> problems();

  /// 開啟對應的系統設定頁。
  Future<void> open(ReadinessItem item);

  /// 電量百分比；不支援時為 null。
  Future<int?> battery();

  /// 以系統分享選單傳出文字；不支援時回傳 false。
  Future<bool> share(String text);
}

/// Android：`DeviceStatus.kt`（channel `app.nextak/device`）。其他平台見 PLATFORM-GAPS。
class AndroidDeviceStatus implements DeviceStatus {
  const AndroidDeviceStatus();

  static const _channel = MethodChannel('app.nextak/device');

  static Future<T?> _call<T>(String method, [Object? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<List<ReadinessItem>> problems() async {
    final s = await _call<Map<Object?, Object?>>('status');
    if (s == null) return const [];
    return [
      if (s['location'] == false)
        ReadinessItem.location
      else if (s['precise'] == false)
        ReadinessItem.precise,
      if (s['gps'] == false) ReadinessItem.gps,
      if (s['notifications'] == false) ReadinessItem.notifications,
      if (s['unrestricted'] == false) ReadinessItem.battery,
      if (s['powerSave'] == true) ReadinessItem.powerSave,
    ];
  }

  @override
  Future<void> open(ReadinessItem item) async {
    await _call<bool>('open', {'what': item.name});
  }

  @override
  Future<int?> battery() => _call<int>('battery');

  @override
  Future<bool> share(String text) async =>
      await _call<bool>('share', {'text': text}) ?? false;
}

class NoDeviceStatus implements DeviceStatus {
  const NoDeviceStatus();

  @override
  Future<List<ReadinessItem>> problems() async => const [];

  @override
  Future<void> open(ReadinessItem item) async {}

  @override
  Future<int?> battery() async => null;

  @override
  Future<bool> share(String text) async => false;
}

DeviceStatus platformDeviceStatus() => !kIsWeb && Platform.isAndroid
    ? const AndroidDeviceStatus()
    : const NoDeviceStatus();
