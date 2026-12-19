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

  bool _nightMode = false;

  /// 夜間紅光模式（ROADMAP 1.19）：整個畫面改為暗紅色，夜間不刺眼、不影響暗適應。
  bool get nightMode => _nightMode;

  Future<void> setNightMode(bool on) async {
    if (on == _nightMode) return;
    _nightMode = on;
    notifyListeners();
    await _save();
  }

  /// 常駐工具列的工具（依順序）；其他工具在「更多」裡。null 表示用預設。
  static const defaultToolbar = ['links', 'chat', 'mark', 'nav'];

  /// 常駐工具最多幾個（直式底部列寬度限制）。
  static const maxToolbar = 5;

  List<String> _toolbar = defaultToolbar;
  List<String> get toolbar => _toolbar;

  Future<void> setToolbar(List<String> ids) async {
    final clean = <String>[];
    for (final id in ids) {
      if (!clean.contains(id) && clean.length < maxToolbar) clean.add(id);
    }
    if (listEquals(clean, _toolbar)) return;
    _toolbar = clean;
    notifyListeners();
    await _save();
  }

  /// 側邊面板（聊天、工具清單）的不透明度（0.4–1.0），可看到後面的地圖。
  static const defaultPanelOpacity = 0.9;
  static const minPanelOpacity = 0.4;
  double _panelOpacity = defaultPanelOpacity;
  double get panelOpacity => _panelOpacity;

  Future<void> setPanelOpacity(double v) async {
    final c = v.clamp(minPanelOpacity, 1.0).toDouble();
    if (c == _panelOpacity) return;
    _panelOpacity = c;
    notifyListeners();
    await _save();
  }

  /// 直式時工具列放在下方（單手拇指好按）；預設在上方右側，與 ATAK 相同（ROADMAP 0.17）。
  /// 橫式一律在上方右側。
  bool _toolbarAtBottom = false;
  bool get toolbarAtBottom => _toolbarAtBottom;

  Future<void> setToolbarAtBottom(bool v) async {
    if (v == _toolbarAtBottom) return;
    _toolbarAtBottom = v;
    notifyListeners();
    await _save();
  }

  /// 地圖上可隱藏的圖層（ROADMAP 1.36）；自己、求救、導航目的地永遠顯示。
  Set<MapLayer> _hidden = {};
  Set<MapLayer> get hiddenLayers => Set.unmodifiable(_hidden);
  bool layerVisible(MapLayer l) => !_hidden.contains(l);

  Future<void> setLayerVisible(MapLayer l, bool visible) async {
    if (visible == layerVisible(l)) return;
    _hidden = {..._hidden};
    visible ? _hidden.remove(l) : _hidden.add(l);
    notifyListeners();
    await _save();
  }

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
      _nightMode = j['nightMode'] == true;
      final tb = j['toolbar'];
      if (tb is List) {
        _toolbar = [for (final id in tb.whereType<String>()) id]
            .take(maxToolbar)
            .toSet()
            .toList();
      }
      _toolbarAtBottom = j['toolbarAtBottom'] == true;
      final po = j['panelOpacity'];
      if (po is num && po.isFinite) {
        _panelOpacity = po.toDouble().clamp(minPanelOpacity, 1.0).toDouble();
      }
      final hl = j['hiddenLayers'];
      if (hl is List) {
        _hidden = {
          for (final l in MapLayer.values)
            if (hl.contains(l.name)) l,
        };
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

  Future<void> _saving = Future.value();

  /// 依序存檔（快速連續切換時最後一次為準），寫暫存檔再改名，避免檔案損壞。
  Future<void> _save() {
    final f = _file;
    if (f == null) return Future.value();
    final data = jsonEncode({
      'keepStaleSeconds': _keepStale.inSeconds,
      'coordFormat': _coordFormat.name,
      'nightMode': _nightMode,
      'toolbar': _toolbar,
      'panelOpacity': _panelOpacity,
      'toolbarAtBottom': _toolbarAtBottom,
      'hiddenLayers': [for (final l in _hidden) l.name],
    });
    return _saving = _saving
        .then((_) async {
          await f.parent.create(recursive: true);
          final tmp = File('${f.path}.tmp');
          await tmp.writeAsString(data);
          await tmp.rename(f.path);
        })
        .catchError((Object _) {
          // 寫入失敗時保留記憶體中的設定，下次變更再寫。
        });
  }
}

/// 地圖圖層分類（ROADMAP 1.36）。
enum MapLayer {
  /// 隊友位置。
  teammates,

  /// 標記（自己與收到的）。
  markers,

  /// 圖形、電子圍籬、範圍環。
  drawings,

  /// 隊友分享的路線、規劃路線、移動軌跡。
  routes,
}
