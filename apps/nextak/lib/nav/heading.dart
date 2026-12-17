import 'dart:io';

import 'package:flutter/services.dart';

/// 手機朝向（真北方位角，0–360°，順時針）。測試時可替換。
abstract class HeadingSource {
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
  Stream<double> headings({double? lat, double? lon}) {
    if (!Platform.isAndroid) return const Stream.empty();
    return _channel
        .receiveBroadcastStream({'lat': lat, 'lon': lon})
        .map((v) => (v as num).toDouble());
  }
}
