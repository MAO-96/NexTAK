import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import '../l10n/app_localizations.dart';
import 'geo.dart';
import 'map_config.dart';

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
  });

  /// MapLibre 樣式網址或樣式 JSON（由 Basemap.styleString 產生）。
  final String style;
  final ValueChanged<NexTakMapController> onReady;

  /// 點選地圖上的單位時呼叫（參數為顯示名稱）。
  final ValueChanged<String>? onUnitTap;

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
      onMapCreated: (c) {
        final ctrl = _MapLibreController(
          c,
          (label) => widget.onUnitTap?.call(label),
        );
        _controller = ctrl;
        widget.onReady(ctrl);
      },
    );
  }
}

/// 地圖上的單位種類。
enum MapUnitKind { self, contact, marker }

/// 要畫在地圖上的單位（與地圖引擎無關）。
class MapUnit {
  const MapUnit({
    required this.id,
    required this.lat,
    required this.lon,
    required this.label,
    required this.kind,
  });

  final String id;
  final double lat;
  final double lon;
  final String label;
  final MapUnitKind kind;
}

/// 與地圖引擎無關的地圖操作介面。
abstract class NexTakMapController {
  /// 以 [units] 取代目前畫面上的所有單位（依 id 新增、移動、移除）。
  Future<void> setUnits(List<MapUnit> units);

  Future<void> showMarker(double lat, double lon);
  Future<(double, double)> center();

  /// 目前畫面範圍（離線下載「目前畫面區域」用）。
  Future<GeoBounds> visibleBounds();
}

class _MapLibreController implements NexTakMapController {
  _MapLibreController(this._c, this._onTap) {
    _c.onCircleTapped.add((circle) {
      final label = _labels[circle.id];
      if (label != null) _onTap(label);
    });
  }

  final MapLibreMapController _c;
  final ValueChanged<String> _onTap;
  final Map<String, Circle> _units = {};
  final Map<String, String> _labels = {};
  Future<void> _pending = Future.value();

  static String _color(MapUnitKind k) => switch (k) {
    MapUnitKind.self => '#2979FF',
    MapUnitKind.contact => '#00BCD4',
    MapUnitKind.marker => '#FFC107',
  };

  @override
  Future<void> setUnits(List<MapUnit> units) {
    // 依序執行，避免兩次更新交錯造成重複的圓點。
    return _pending = _pending.then((_) => _apply(units)).catchError((_) {});
  }

  Future<void> _apply(List<MapUnit> units) async {
    final wanted = {for (final u in units) u.id: u};
    for (final id in _units.keys.toList()) {
      if (!wanted.containsKey(id)) {
        final c = _units.remove(id)!;
        _labels.remove(c.id);
        await _c.removeCircle(c);
      }
    }
    for (final u in units) {
      final opts = CircleOptions(
        geometry: LatLng(u.lat, u.lon),
        circleRadius: u.kind == MapUnitKind.self ? 9 : 7,
        circleColor: _color(u.kind),
        circleStrokeWidth: 2,
        circleStrokeColor: '#FFFFFF',
      );
      final existing = _units[u.id];
      if (existing == null) {
        final c = await _c.addCircle(opts);
        _units[u.id] = c;
        _labels[c.id] = u.label;
      } else {
        await _c.updateCircle(existing, opts);
        _labels[existing.id] = u.label;
      }
    }
  }

  Future<void> setStyle(String style) => _c.setStyle(style);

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
