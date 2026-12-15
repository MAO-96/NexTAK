import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:maplibre_gl/maplibre_gl.dart';

import 'map_config.dart';

/// 地圖引擎是否支援目前平台。maplibre_gl 0.28 只支援 Android、iOS、Web；
/// Windows 缺口見 docs/PLATFORM-GAPS.md WIN-04。
bool get mapSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

/// 地圖畫面。地圖物件模型不依賴 MapLibre 型別（AGENTS.md §7），
/// 對外只用經緯度與 [NexTakMapController]。
class NexTakMap extends StatelessWidget {
  const NexTakMap({super.key, required this.onReady});

  final ValueChanged<NexTakMapController> onReady;

  @override
  Widget build(BuildContext context) {
    if (!mapSupported) {
      return const _UnsupportedMap();
    }
    return MapLibreMap(
      styleString: MapConfig.defaultStyleUrl,
      initialCameraPosition: const CameraPosition(
        target: LatLng(MapConfig.initialLat, MapConfig.initialLon),
        zoom: MapConfig.initialZoom,
      ),
      onMapCreated: (c) => onReady(_MapLibreController(c)),
    );
  }
}

/// 與地圖引擎無關的地圖操作介面。
abstract class NexTakMapController {
  Future<void> showMarker(double lat, double lon);
  Future<(double, double)> center();
}

class _MapLibreController implements NexTakMapController {
  _MapLibreController(this._c);

  final MapLibreMapController _c;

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
}

class _UnsupportedMap extends StatelessWidget {
  const _UnsupportedMap();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: Color(0xFF1B1B1B),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            '此平台尚未支援地圖（見 docs/PLATFORM-GAPS.md WIN-04）。\n其他功能仍可使用。',
            textAlign: TextAlign.center,
            key: Key('map-unsupported'),
          ),
        ),
      ),
    );
  }
}
