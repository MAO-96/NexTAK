import 'dart:async';
import 'dart:typed_data';

import 'package:nextak/nav/nav_controller.dart';
import 'package:nextak/nav/route_bridge.dart';

/// 沿經線往北的直線路線：每 0.001 度一點（約 111 m），中間一個右轉指示。
RouteDto lineRoute({
  double lat0 = 25.0,
  double lon = 121.0,
  int points = 5,
  bool online = false,
  TravelModeDto mode = TravelModeDto.drive,
}) {
  final pts = [
    for (var i = 0; i < points; i++)
      GeoPointDto(lat: lat0 + i * 0.001, lon: lon),
  ];
  final dist = [for (var i = 0; i < points; i++) i * 111.2];
  final time = [for (var i = 0; i < points; i++) i * 10.0];
  return RouteDto(
    mode: mode,
    online: online,
    points: pts,
    cumDistM: Float64List.fromList(dist),
    cumTimeS: Float64List.fromList(time),
    maneuvers: [
      const ManeuverDto(
        kind: ManeuverKindDto.depart,
        modifier: ModifierDto.none,
        road: 'North Rd',
        pointIndex: 0,
        distanceM: 0,
      ),
      ManeuverDto(
        kind: ManeuverKindDto.turn,
        modifier: ModifierDto.right,
        road: 'East Rd',
        pointIndex: 2,
        distanceM: dist[2],
      ),
      ManeuverDto(
        kind: ManeuverKindDto.arrive,
        modifier: ModifierDto.none,
        pointIndex: points - 1,
        distanceM: dist.last,
      ),
    ],
    distanceM: dist.last,
    durationS: time.last,
  );
}

NavProgressDto progressAt(
  RouteDto r,
  double along, {
  bool offRoute = false,
  bool arrived = false,
}) {
  final next = r.maneuvers.indexWhere(
    (m) => m.kind != ManeuverKindDto.depart && m.distanceM > along + 0.5,
  );
  return NavProgressDto(
    snapped: GeoPointDto(lat: 25.0 + along / 111200, lon: 121.0),
    alongM: along,
    remainingM: arrived ? 0 : r.distanceM - along,
    remainingS: arrived ? 0 : (r.distanceM - along) / 11.12,
    nextManeuver: next < 0 ? null : next,
    distanceToNextM: next < 0 ? 0 : r.maneuvers[next].distanceM - along,
    deviationM: offRoute ? 200 : 1,
    offRoute: offRoute,
    arrived: arrived,
  );
}

class FakeRouteBridge implements RouteBridge {
  RouteDto route = lineRoute();
  Object? offlineError;
  final offlineCalls = <(GeoPointDto, GeoPointDto, TravelModeDto)>[];
  final started = <RouteDto>[];
  int stopped = 0;

  /// 依定位緯度回傳的進度（測試設定）。
  NavProgressDto Function(double lat, double lon)? progress;
  List<RouteRegionDto> regions = const [];
  StreamController<RouteImportEventDto>? importEvents;
  String? lastImportOut;
  bool cancelled = false;

  @override
  Stream<RouteImportEventDto> importPbf(
    String pbfPath,
    BoundsDto bounds,
    String outPath,
  ) {
    lastImportOut = outPath;
    importEvents = StreamController<RouteImportEventDto>();
    return importEvents!.stream;
  }

  @override
  void cancelImport() => cancelled = true;

  @override
  Future<RouteGraphInfoDto> graphInfo(String path) async =>
      throw UnimplementedError();

  @override
  void releaseGraph(String path) {}

  @override
  Future<RouteDto> computeOffline(
    String graphPath,
    GeoPointDto from,
    GeoPointDto to,
    TravelModeDto mode,
  ) async {
    offlineCalls.add((from, to, mode));
    final e = offlineError;
    if (e != null) throw e;
    return route;
  }

  @override
  String onlineRequestPath(GeoPointDto from, GeoPointDto to) =>
      'route/v1/driving/${from.lon},${from.lat};${to.lon},${to.lat}?steps=true';

  @override
  Future<RouteDto> parseOnline(String json, TravelModeDto mode) async {
    if (!json.contains('"Ok"')) {
      throw Exception('ROUTE_ONLINE_NO_ROUTE: x');
    }
    return lineRoute(online: true, mode: mode);
  }

  @override
  Future<List<RouteRegionDto>> regionsCovering(
    String indexPath,
    BoundsDto bounds,
  ) async => regions;

  @override
  String? checkBounds(BoundsDto bounds) =>
      bounds.east - bounds.west > 3 ? 'ROUTE_AREA_TOO_LARGE' : null;

  @override
  void navStart(RouteDto route, double arriveRadiusM, double offRouteM) =>
      started.add(route);

  @override
  NavProgressDto? navUpdate(double lat, double lon, double? accuracyM) =>
      progress?.call(lat, lon);

  @override
  void navStop() => stopped++;

  @override
  List<GeoPointDto> simplify(List<GeoPointDto> points, int max) =>
      points.length <= max ? points : points.sublist(0, max);
}

class FakeSharer implements RouteSharer {
  FakeSharer({
    this.updateInterval = const Duration(seconds: 30),
    this.maxPoints = 100,
  });

  bool connected = true;
  final shared = <SharedRouteDto>[];
  final removed = <String>[];

  @override
  bool get canShare => connected;

  @override
  final Duration updateInterval;

  @override
  final int maxPoints;

  @override
  void share(SharedRouteDto route) => shared.add(route);

  @override
  void remove(String uid) => removed.add(uid);
}

class FakeVoice implements VoicePrompter {
  final spoken = <String>[];

  @override
  Future<void> speak(String text, String languageTag) async => spoken.add(text);

  @override
  Future<void> stop() async {}
}
