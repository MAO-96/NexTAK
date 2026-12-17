import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../src/rust/api/coords.dart' show CoordFormatDto;

/// 地圖顯示設定（「設定」→ 地圖）：過期單位保留時間（ROADMAP 1.8）、座標格式（ROADMAP 1.9）。
/// 存於 `<ApplicationSupport>/ui/display.json`。
class DisplaySettings extends ChangeNotifier {
  DisplaySettings({this.rootDir});

  static const defaultCoordFormat = CoordFormatDto.degreesMinutesSeconds;

  CoordFormatDto _coordFormat = defaultCoordFormat;

  /// 地圖準星與單位資訊顯示的座標格式。
  CoordFormatDto get coordFormat => _coordFormat;

  final Directory? rootDir;

  /// 可選的保留時間。
  static const choices = [
    Duration(seconds: 30),
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(hours: 1),
  ];

  static const defaultKeepStale = Duration(minutes: 5);

  Duration _keepStale = defaultKeepStale;

  /// 單位過期後還留在地圖上（淡化顯示）多久才移除。
  Duration get keepStale => _keepStale;

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/display.json');

  Future<void> init() async {
    final f = _file;
    if (f == null || !await f.exists()) return;
    try {
      final j = jsonDecode(await f.readAsString());
      if (j is! Map) return;
      final s = j['keepStaleSeconds'];
      if (s is int) {
        final d = Duration(seconds: s);
        if (choices.contains(d)) _keepStale = d;
      }
      final cf = j['coordFormat'];
      for (final c in CoordFormatDto.values) {
        if (c.name == cf) _coordFormat = c;
      }
    } on FormatException {
      // 檔案損壞時用預設值。
    }
  }

  Future<void> setKeepStale(Duration d) async {
    if (!choices.contains(d) || d == _keepStale) return;
    _keepStale = d;
    notifyListeners();
    await _save();
  }

  Future<void> setCoordFormat(CoordFormatDto f) async {
    if (f == _coordFormat) return;
    _coordFormat = f;
    notifyListeners();
    await _save();
  }

  Future<void> _save() async {
    final f = _file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    await f.writeAsString(
      jsonEncode({
        'keepStaleSeconds': _keepStale.inSeconds,
        'coordFormat': _coordFormat.name,
      }),
    );
  }
}
