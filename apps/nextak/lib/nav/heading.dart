import 'dart:io';

import 'package:flutter/services.dart';

/// 手機朝向（真北方位角，0–360°，順時針）。測試時可替換。
abstract class HeadingSource {
  /// 這個平台有沒有指南針可用（地圖朝向模式依此決定能不能進入）。
  bool get available;

  /// `lat`、`lon` 是目前位置，用來把磁北換算成真北（磁偏角）；不知道時傳 null。
  /// 沒有指南針的裝置或平台：串流直接結束、不送值。
  Stream<double> headings({double? lat, double? lon});
}

/// Android 旋轉向量感測器（MainActivity 的 `app.nextak/heading`），在原生端依位置
/// 加上磁偏角；其他平台沒有（PLATFORM-GAPS IOS-20、WIN-22），方向箭頭改以北方為上。
class DeviceHeadingSource implements HeadingSource {
  const DeviceHeadingSource();

  static const _channel = EventChannel('app.nextak/heading');

  @override
  bool get available => Platform.isAndroid;

  /// 導航箭頭與地圖朝向模式共用一條串流：原生端只有一個接收者，第二次
  /// receiveBroadcastStream 會取代第一個，其中一個取消也會關掉感測器。
  /// EventChannel 的廣播串流在最後一個聽者取消時才關閉原生感測器。磁偏角用第一個聽者的位置
  /// （同一場活動範圍內差異可忽略）。
  static Stream<double>? _shared;

  @override
  Stream<double> headings({double? lat, double? lon}) {
    if (!Platform.isAndroid) return const Stream.empty();
    return _shared ??= _channel
        .receiveBroadcastStream({'lat': lat, 'lon': lon})
        .map((v) => (v as num).toDouble());
  }
}
