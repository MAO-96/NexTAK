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
  const NexTakMap({super.key, required this.style, required this.onReady});

  /// MapLibre 樣式網址或樣式 JSON（由 Basemap.styleString 產生）。
  final String style;
  final ValueChanged<NexTakMapController> onReady;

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
        final ctrl = _MapLibreController(c);
        _controller = ctrl;
        widget.onReady(ctrl);
      },
    );
  }
}

/// 與地圖引擎無關的地圖操作介面。
abstract class NexTakMapController {
  Future<void> showMarker(double lat, double lon);
  Future<(double, double)> center();

  /// 目前畫面範圍（離線下載「目前畫面區域」用）。
  Future<GeoBounds> visibleBounds();
}

class _MapLibreController implements NexTakMapController {
  _MapLibreController(this._c);

  final MapLibreMapController _c;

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
