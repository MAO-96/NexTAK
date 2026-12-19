import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../l10n/app_localizations.dart';
import 'geo.dart';
import 'map_config.dart';
import 'unit_symbols.dart';

/// 地圖引擎是否支援目前平台。maplibre_gl 0.28 只支援 Android、iOS、Web；
/// Windows 缺口見 docs/PLATFORM-GAPS.md WIN-04。
bool get mapSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

/// 地圖畫面。地圖物件模型不依賴 MapLibre 型別（AGENTS.md §7），
/// 對外只用經緯度、[GeoBounds] 與 [NexTakMapController]。
class NexTakMap extends StatefulWidget {
  const NexTakMap({
    super.key,
    required this.style,
    required this.onReady,
    this.onUnitTap,
    this.onLongPress,
    this.onRouteTap,
    this.onTiltChanged,
    this.onIdle,
    this.onCamera,
    this.rotateAndTilt = true,
  });

  /// MapLibre 樣式網址或樣式 JSON（由 Basemap.styleString 產生）。
  final String style;
  final ValueChanged<NexTakMapController> onReady;

  /// 點選地圖上的單位時呼叫（參數為 [MapUnit.id]）。
  final ValueChanged<String>? onUnitTap;

  /// 長按地圖（緯度, 經度），例如選導航終點。
  final void Function(double lat, double lon)? onLongPress;

  /// 點選路線時呼叫（參數為路線 id）。
  final ValueChanged<String>? onRouteTap;

  /// 畫面停止移動後回報是否為傾斜（3D）視角，包含使用者以兩指手勢傾斜。
  final ValueChanged<bool>? onTiltChanged;

  /// 畫面停止移動後呼叫（更新準星座標等）。
  final VoidCallback? onIdle;

  /// 畫面停止移動後回報視角（比例尺、指北針用，ROADMAP 1.32）。
  final ValueChanged<MapCamera>? onCamera;

  /// 允許兩指旋轉與傾斜；選下載範圍時關掉，畫面框才對得上經緯度範圍。
  final bool rotateAndTilt;

  @override
  State<NexTakMap> createState() => _NexTakMapState();
}

class _NexTakMapState extends State<NexTakMap> {
  _MapLibreController? _controller;

  @override
  void didUpdateWidget(NexTakMap old) {
    super.didUpdateWidget(old);
    // 換底圖時保留目前視角，只換樣式。
    if (old.style != widget.style) _controller?.setStyle(widget.style);
  }

  @override
  Widget build(BuildContext context) {
    if (!mapSupported) {
      return const _UnsupportedMap();
    }
    return MapLibreMap(
      styleString: widget.style,
      initialCameraPosition: const CameraPosition(
        target: LatLng(MapConfig.initialLat, MapConfig.initialLon),
        zoom: MapConfig.initialZoom,
      ),
      // 追蹤視角，center()、3D 切換與傾斜狀態才會是目前畫面而不是啟動時的位置。
      trackCameraPosition: true,
      // 指北針由 App 自己畫（右下按鈕列），避免原生指北針蓋住右上工具列。
      compassEnabled: false,
      rotateGesturesEnabled: widget.rotateAndTilt,
      tiltGesturesEnabled: widget.rotateAndTilt,
      // 圖形填色在最下層：不蓋住隊友圓點、標記與線，也不搶它們的點選。
      annotationOrder: const [
        AnnotationType.fill,
        AnnotationType.line,
        AnnotationType.symbol,
        AnnotationType.circle,
      ],
      onCameraIdle: () {
        final c = _controller;
        if (c != null) {
          widget.onTiltChanged?.call(c.tilted);
          if (c.camera case final cam?) widget.onCamera?.call(cam);
        }
        widget.onIdle?.call();
      },
      // 換底圖時 MapLibre 會清掉所有圖示、圓點與線，樣式載入後重畫。
      onStyleLoadedCallback: () => _controller?.onStyleLoaded(),
      onMapLongClick: (_, latLng) =>
          widget.onLongPress?.call(latLng.latitude, latLng.longitude),
      onMapCreated: (c) {
        final ctrl = _MapLibreController(
          c,
          (id) => widget.onUnitTap?.call(id),
          (id) => widget.onRouteTap?.call(id),
        );
        _controller = ctrl;
        widget.onReady(ctrl);
      },
    );
  }
}

/// 目前視角（與地圖引擎無關）。
class MapCamera {
  const MapCamera({
    required this.lat,
    required this.lon,
    required this.zoom,
    this.bearing = 0,
    this.tilt = 0,
  });

  final double lat;
  final double lon;
  final double zoom;

  /// 畫面上方對應的真方位（0–360°，順時針）。
  final double bearing;
  final double tilt;
}

/// 地圖上的單位種類。
enum MapUnitKind { self, contact, marker, destination, emergency }

/// 地圖上的路線種類。
enum MapRouteKind {
  /// 自己正在導航或預覽的路線。
  own,

  /// 隊友分享的路線。
  team,

  /// 移動軌跡（ROADMAP 1.7）。
  track,

  /// 距離方位線（ROADMAP 1.10）。
  measure,

  /// 追蹤線（bloodhound，ROADMAP 1.10）。
  hound,

  /// 電子圍籬外框（ROADMAP 1.11）。
  fence,

  /// 使用者畫的圖形（ROADMAP 1.14）。
  shape,

  /// 範圍環與靶心（ROADMAP 1.15）。
  ring,

  /// 規劃路線（ROADMAP 1.18）。
  plan,

  /// 路線上會被觀察點看到的路段（ROADMAP 1.26）。
  exposure,
}

/// 要畫在地圖上的路線（與地圖引擎無關）。
class MapRoute {
  const MapRoute({
    required this.id,
    required this.points,
    required this.kind,
    this.color,
    this.fillColor,
    this.fillOpacity = 0.25,
  });

  final String id;

  /// (緯度, 經度)
  final List<(double, double)> points;
  final MapRouteKind kind;

  /// 線的顏色（#RRGGBB）；null 時依 [kind]。
  final String? color;

  /// 封閉圖形的填色（#RRGGBB）；null 時不填色。[points] 需首尾相同。
  final String? fillColor;
  final double fillOpacity;
}

/// 要畫在地圖上的單位（與地圖引擎無關）。
class MapUnit {
  const MapUnit({
    required this.id,
    required this.lat,
    required this.lon,
    required this.label,
    required this.kind,
    this.color,
    this.opacity = 1,
    this.frame,
  });

  final String id;
  final double lat;
  final double lon;
  final String label;
  final MapUnitKind kind;

  /// 圓點顏色（#RRGGBB，例如隊友的隊伍色）；null 時依 [kind] 的預設色。
  final String? color;

  /// 不透明度（0–1）；久未更新或已過期的單位淡化（ROADMAP 1.8）。
  final double opacity;

  /// 敵我框形（ROADMAP 1.16）；有值時畫成框形圖示加名稱，否則畫圓點。
  final UnitFrame? frame;
}

/// 疊在地圖上的一張圖（例如可視範圍，ROADMAP 1.25），以四邊經緯度定位。
class MapImageOverlay {
  const MapImageOverlay({
    required this.png,
    required this.north,
    required this.south,
    required this.east,
    required this.west,
  });

  final Uint8List png;
  final double north;
  final double south;
  final double east;
  final double west;
}

/// 與地圖引擎無關的地圖操作介面。
abstract class NexTakMapController {
  /// 顯示（或以 null 移除）疊圖；畫在路線與標記下方。
  Future<void> setOverlay(MapImageOverlay? overlay);

  /// 以 [units] 取代目前畫面上的所有單位（依 id 新增、移動、移除）。
  Future<void> setUnits(List<MapUnit> units);

  Future<void> showMarker(double lat, double lon);
  Future<(double, double)> center();

  /// 目前畫面範圍（離線下載「目前畫面區域」用）。
  Future<GeoBounds> visibleBounds();

  /// 以 [routes] 取代目前畫面上的所有路線。
  Future<void> setRoutes(List<MapRoute> routes);

  /// 移動視角（導航跟隨用）。
  Future<void> moveTo(double lat, double lon, {double? zoom});

  /// 切換平面／傾斜（3D）視角；回傳切換後是否為 3D。
  /// OpenFreeMap 底圖在 3D 視角下顯示建物高度（OSM 建物資料，離線區域也有）。
  Future<bool> toggle3d();

  /// 跟隨模式：把畫面中心移到 (lat, lon)，保留縮放與傾斜；[bearing] 有值時
  /// 一併旋轉地圖（朝向模式）。[animate] 為 false 時立即移動（朝向連續更新用）。
  Future<void> follow(double lat, double lon, {double? bearing, bool animate});

  /// 轉回北朝上。
  Future<void> resetNorth();

  /// 放大（正）或縮小（負）[delta] 級，縮放鈕用。
  Future<void> zoomBy(double delta);

  /// 只旋轉地圖（不移動中心），導航中的朝向模式用。
  Future<void> setBearing(double bearing);
}

/// 3D 視角的傾斜角度與最小縮放（建物從 zoom 14 起才有高度）。
const double kTilt3d = 60;
const double kZoom3d = 16;

/// 傾斜超過這個角度就視為 3D 視角。
const double kTiltThreshold = 5;

class _MapLibreController implements NexTakMapController {
  _MapLibreController(this._c, this._onTap, this._onRouteTap) {
    _c.onCircleTapped.add((circle) {
      final id = _unitIds[circle.id];
      if (id != null) _onTap(id);
    });
    _c.onLineTapped.add((line) {
      final id = _lineIds[line.id];
      if (id != null) _onRouteTap(id);
    });
    _c.onFillTapped.add((fill) {
      final id = _fillIds[fill.id];
      if (id != null) _onRouteTap(id);
    });
    _c.onSymbolTapped.add((symbol) {
      final id = _symbolIds[symbol.id];
      if (id != null) _onTap(id);
    });
  }

  /// 框形標記（ROADMAP 1.16）：單位 id → 圖示；圖示 id → 單位 id。
  final Map<String, Symbol> _symbols = {};
  final Map<String, String> _symbolIds = {};

  /// 已加進目前樣式的圖示：「框形|名稱」→ 圖示名稱。
  final Map<String, String> _images = {};
  int _imageSeq = 0;

  /// 最後一次要求畫的單位與路線，樣式重新載入後重畫用。
  MapImageOverlay? _lastOverlay;
  List<MapUnit> _lastUnits = const [];
  List<MapRoute> _lastRoutes = const [];

  /// 樣式載入（首次或換底圖）後，MapLibre 已清空所有註記與圖片：
  /// 清掉本地對照表，再把最後一次的單位與路線重畫一次。
  void onStyleLoaded() {
    _pending = _pending
        .then((_) async {
          _units.clear();
          _unitIds.clear();
          _symbols.clear();
          _symbolIds.clear();
          _images.clear();
          _lines.clear();
          _lineSigs.clear();
          _lineIds.clear();
          _fills.clear();
          _fillSigs.clear();
          _fillIds.clear();
          // 樣式載入前已排隊的更新可能把舊物件寫進新的註記管理器，
          // 先全部清掉，避免留下沒人追蹤、永遠不會移除的殘影。
          for (final clear in [
            _c.clearCircles,
            _c.clearSymbols,
            _c.clearLines,
            _c.clearFills,
          ]) {
            try {
              await clear();
            } catch (_) {}
          }
          try {
            await _c.setSymbolIconAllowOverlap(true);
            await _c.setSymbolIconIgnorePlacement(true);
          } catch (_) {}
          try {
            await _apply(_lastUnits);
          } catch (_) {}
          try {
            await _applyRoutes(_lastRoutes);
          } catch (_) {}
          try {
            await _applyOverlay(_lastOverlay, styleReloaded: true);
          } catch (_) {}
        })
        .catchError((_) {});
  }

  Future<String> _imageFor(UnitFrame frame, String label) async {
    final key = '${frame.name}|${unitLabelText(label)}';
    final have = _images[key];
    if (have != null) return have;
    final img = await renderUnitSymbol(frame, label);
    final name = 'nx-unit-${_imageSeq++}';
    await _c.addImage(name, img.png, false, img.pixelRatio);
    _images[key] = name;
    return name;
  }

  /// 圖形填色（ROADMAP 1.14）：路線 id → 填色、內容摘要；填色 id → 路線 id。
  final Map<String, Fill> _fills = {};
  final Map<String, String> _fillSigs = {};
  final Map<String, String> _fillIds = {};

  final MapLibreMapController _c;
  final ValueChanged<String> _onTap;
  final ValueChanged<String> _onRouteTap;
  final Map<String, Line> _lines = {};

  /// 每條線上次畫的內容摘要；沒變就不再送給地圖引擎（軌跡可能有上萬點）。
  final Map<String, String> _lineSigs = {};
  final Map<String, String> _lineIds = {};
  final Map<String, Circle> _units = {};

  /// 圓點 id → [MapUnit.id]。
  final Map<String, String> _unitIds = {};
  Future<void> _pending = Future.value();

  static String _color(MapUnitKind k) => switch (k) {
    MapUnitKind.self => '#2979FF',
    MapUnitKind.contact => '#00BCD4',
    MapUnitKind.marker => '#FFC107',
    MapUnitKind.destination => '#E53935',
    MapUnitKind.emergency => '#FF1744',
  };

  @override
  Future<void> setUnits(List<MapUnit> units) {
    // 依序執行，避免兩次更新交錯造成重複的圓點。
    _lastUnits = units;
    return _pending = _pending.then((_) => _apply(units)).catchError((_) {});
  }

  Future<void> _apply(List<MapUnit> units) async {
    // 先依 id 去重（同 id 以最後一筆為準），再分成圓點與框形。
    final wanted = {for (final u in units) u.id: u};
    final circles = {
      for (final u in wanted.values)
        if (u.frame == null) u.id: u,
    };
    final framed = {
      for (final u in wanted.values)
        if (u.frame != null) u.id: u,
    };
    for (final id in _units.keys.toList()) {
      if (!circles.containsKey(id)) {
        final c = _units.remove(id)!;
        _unitIds.remove(c.id);
        await _c.removeCircle(c);
      }
    }
    for (final id in _symbols.keys.toList()) {
      if (!framed.containsKey(id)) {
        final s = _symbols.remove(id)!;
        _symbolIds.remove(s.id);
        await _c.removeSymbol(s);
      }
    }
    for (final u in framed.values) {
      try {
        final opts = SymbolOptions(
          geometry: LatLng(u.lat, u.lon),
          iconImage: await _imageFor(u.frame!, u.label),
          iconOpacity: u.opacity,
        );
        final existing = _symbols[u.id];
        if (existing == null) {
          final s = await _c.addSymbol(opts);
          _symbols[u.id] = s;
          _symbolIds[s.id] = u.id;
        } else {
          await _c.updateSymbol(existing, opts);
        }
      } catch (_) {
        // 單一圖示失敗不影響其他單位。
      }
    }
    for (final u in circles.values) {
      try {
        final opts = CircleOptions(
          geometry: LatLng(u.lat, u.lon),
          circleRadius: switch (u.kind) {
            MapUnitKind.emergency => 11,
            MapUnitKind.self => 9,
            _ => 7,
          },
          circleColor: u.color ?? _color(u.kind),
          circleStrokeWidth: u.kind == MapUnitKind.emergency ? 4 : 2,
          circleStrokeColor: '#FFFFFF',
          circleOpacity: u.opacity,
          circleStrokeOpacity: u.opacity,
        );
        final existing = _units[u.id];
        if (existing == null) {
          final c = await _c.addCircle(opts);
          _units[u.id] = c;
          _unitIds[c.id] = u.id;
        } else {
          await _c.updateCircle(existing, opts);
          _unitIds[existing.id] = u.id;
        }
      } catch (_) {
        // 單一圓點失敗不影響其他單位。
      }
    }
  }

  @override
  Future<void> setRoutes(List<MapRoute> routes) {
    _lastRoutes = routes;
    return _pending = _pending
        .then((_) => _applyRoutes(routes))
        .catchError((_) {});
  }

  Future<void> _applyFills(List<MapRoute> routes) async {
    final wanted = {
      for (final r in routes)
        if (r.fillColor != null && r.points.length >= 4) r.id: r,
    };
    for (final id in _fills.keys.toList()) {
      if (!wanted.containsKey(id)) {
        final f = _fills.remove(id)!;
        _fillSigs.remove(id);
        _fillIds.remove(f.id);
        await _c.removeFill(f);
      }
    }
    for (final r in wanted.values) {
      final sig = '${r.fillColor}|${r.fillOpacity}|${Object.hashAll(r.points)}';
      if (_fills.containsKey(r.id) && _fillSigs[r.id] == sig) continue;
      _fillSigs[r.id] = sig;
      final opts = FillOptions(
        geometry: [
          [for (final (lat, lon) in r.points) LatLng(lat, lon)],
        ],
        fillColor: r.fillColor,
        fillOpacity: r.fillOpacity,
      );
      final existing = _fills[r.id];
      if (existing == null) {
        final f = await _c.addFill(opts);
        _fills[r.id] = f;
        _fillIds[f.id] = r.id;
      } else {
        await _c.updateFill(existing, opts);
      }
    }
  }

  Future<void> _applyRoutes(List<MapRoute> routes) async {
    try {
      await _applyFills(routes);
    } catch (_) {
      // 填色失敗（例如不合法的匯入圖形）不影響路線與軌跡的更新。
    }
    final wanted = {for (final r in routes) r.id: r};
    for (final id in _lines.keys.toList()) {
      if (!wanted.containsKey(id)) {
        final l = _lines.remove(id)!;
        _lineSigs.remove(id);
        _lineIds.remove(l.id);
        await _c.removeLine(l);
      }
    }
    for (final r in routes) {
      if (r.points.length < 2) continue;
      final sig =
          '${r.kind.name}|${r.color}|${r.points.length}|'
          '${r.points.first}|${r.points.last}'
          '${r.kind == MapRouteKind.shape ? '|${Object.hashAll(r.points)}' : ''}';
      if (_lines.containsKey(r.id) && _lineSigs[r.id] == sig) continue;
      _lineSigs[r.id] = sig;
      final opts = LineOptions(
        geometry: [for (final (lat, lon) in r.points) LatLng(lat, lon)],
        lineColor:
            r.color ??
            switch (r.kind) {
              MapRouteKind.own => '#2979FF',
              MapRouteKind.team => '#AB47BC',
              MapRouteKind.track => '#64B5F6',
              MapRouteKind.measure => '#FFEB3B',
              MapRouteKind.hound => '#FF7043',
              MapRouteKind.fence => '#E040FB',
              MapRouteKind.shape => '#FFEB3B',
              MapRouteKind.ring => '#00E5FF',
              MapRouteKind.plan => '#FF9800',
              MapRouteKind.exposure => '#FF1744',
            },
        lineWidth: switch (r.kind) {
          MapRouteKind.own => 6,
          MapRouteKind.team => 4,
          MapRouteKind.track => 3,
          MapRouteKind.measure || MapRouteKind.hound => 3,
          MapRouteKind.fence => 2,
          MapRouteKind.shape => 3,
          MapRouteKind.ring => 2,
          MapRouteKind.plan => 4,
          MapRouteKind.exposure => 7,
        },
        lineOpacity: r.kind == MapRouteKind.track ? 0.6 : 0.85,
      );
      final existing = _lines[r.id];
      if (existing == null) {
        final l = await _c.addLine(opts);
        _lines[r.id] = l;
        _lineIds[l.id] = r.id;
      } else {
        await _c.updateLine(existing, opts);
      }
    }
  }

  @override
  Future<void> moveTo(double lat, double lon, {double? zoom}) =>
      _c.animateCamera(
        zoom == null
            ? CameraUpdate.newLatLng(LatLng(lat, lon))
            : CameraUpdate.newLatLngZoom(LatLng(lat, lon), zoom),
      );

  Future<void> setStyle(String style) => _c.setStyle(style);

  @override
  Future<void> zoomBy(double delta) async {
    await _c.animateCamera(
      CameraUpdate.zoomBy(delta),
      duration: const Duration(milliseconds: 200),
    );
  }

  static const _overlayId = 'nx-overlay';

  @override
  Future<void> setOverlay(MapImageOverlay? overlay) {
    _lastOverlay = overlay;
    return _pending = _pending
        .then((_) => _applyOverlay(overlay))
        .catchError((_) {});
  }

  Future<void> _applyOverlay(
    MapImageOverlay? o, {
    bool styleReloaded = false,
  }) async {
    if (!styleReloaded) {
      try {
        await _c.removeLayer(_overlayId);
      } catch (_) {}
      try {
        await _c.removeSource(_overlayId);
      } catch (_) {}
    }
    if (o == null) return;
    await _c.addImageSource(
      _overlayId,
      o.png,
      LatLngQuad(
        topLeft: LatLng(o.north, o.west),
        topRight: LatLng(o.north, o.east),
        bottomRight: LatLng(o.south, o.east),
        bottomLeft: LatLng(o.south, o.west),
      ),
    );
    // 放在路線、圖形與標記下方，避免蓋住。
    final below = _c.lineManager?.layerIds.firstOrNull;
    if (below != null) {
      try {
        await _c.addImageLayerBelow(_overlayId, _overlayId, below);
        return;
      } catch (_) {}
    }
    await _c.addImageLayer(_overlayId, _overlayId);
  }

  bool get tilted => (_c.cameraPosition?.tilt ?? 0) > kTiltThreshold;

  MapCamera? get camera {
    final c = _c.cameraPosition;
    if (c == null) return null;
    return MapCamera(
      lat: c.target.latitude,
      lon: c.target.longitude,
      zoom: c.zoom,
      bearing: c.bearing,
      tilt: c.tilt,
    );
  }

  @override
  Future<void> follow(
    double lat,
    double lon, {
    double? bearing,
    bool animate = true,
  }) async {
    final cam = _c.cameraPosition;
    final update = CameraUpdate.newCameraPosition(
      CameraPosition(
        target: LatLng(lat, lon),
        zoom: cam?.zoom ?? MapConfig.initialZoom,
        bearing: bearing ?? cam?.bearing ?? 0,
        tilt: cam?.tilt ?? 0,
      ),
    );
    if (animate) {
      await _c.animateCamera(
        update,
        duration: const Duration(milliseconds: 400),
      );
    } else {
      await _c.moveCamera(update);
    }
  }

  @override
  Future<void> setBearing(double bearing) async {
    await _c.moveCamera(CameraUpdate.bearingTo(bearing));
  }

  @override
  Future<void> resetNorth() async {
    await _c.animateCamera(CameraUpdate.bearingTo(0));
  }

  @override
  Future<bool> toggle3d() async {
    final cam = _c.cameraPosition;
    final target =
        cam?.target ?? const LatLng(MapConfig.initialLat, MapConfig.initialLon);
    final zoom = cam?.zoom ?? MapConfig.initialZoom;
    final to3d = !tilted;
    await _c.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(
          target: target,
          zoom: to3d && zoom < kZoom3d ? kZoom3d : zoom,
          bearing: cam?.bearing ?? 0,
          tilt: to3d ? kTilt3d : 0,
        ),
      ),
    );
    return to3d;
  }

  @override
  Future<void> showMarker(double lat, double lon) async {
    await _c.addCircle(
      CircleOptions(
        geometry: LatLng(lat, lon),
        circleRadius: 8,
        circleColor: '#00BCD4',
        circleStrokeWidth: 2,
        circleStrokeColor: '#FFFFFF',
      ),
    );
    await _c.animateCamera(CameraUpdate.newLatLng(LatLng(lat, lon)));
  }

  @override
  Future<(double, double)> center() async {
    final target = _c.cameraPosition?.target;
    return (
      target?.latitude ?? MapConfig.initialLat,
      target?.longitude ?? MapConfig.initialLon,
    );
  }

  @override
  Future<GeoBounds> visibleBounds() async {
    final r = await _c.getVisibleRegion();
    return GeoBounds(
      west: r.southwest.longitude,
      south: r.southwest.latitude,
      east: r.northeast.longitude,
      north: r.northeast.latitude,
    );
  }
}

class _UnsupportedMap extends StatelessWidget {
  const _UnsupportedMap();

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF1B1B1B),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppLocalizations.of(context).mapUnsupported,
            textAlign: TextAlign.center,
            key: const Key('map-unsupported'),
          ),
        ),
      ),
    );
  }
}
