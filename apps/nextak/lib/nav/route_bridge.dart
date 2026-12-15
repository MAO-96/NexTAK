import '../src/rust/api/map.dart' show BoundsDto;
import '../src/rust/api/route.dart' as rust;

export '../src/rust/api/map.dart' show BoundsDto;
export '../src/rust/api/route.dart'
    show
        GeoPointDto,
        ManeuverDto,
        ManeuverKindDto,
        ModifierDto,
        NavProgressDto,
        RouteDto,
        RouteGraphInfoDto,
        RouteImportEventDto,
        RouteRegionDto,
        SharedRouteDto,
        TravelModeDto;

/// UI 與 Rust 路線引擎（core/nextak-route）之間的介面。測試時可替換為假實作。
abstract class RouteBridge {
  /// 從 PBF 匯入道路；串流在完成（`done`）後結束，失敗時以含 `ROUTE_*` 的錯誤結束。
  Stream<rust.RouteImportEventDto> importPbf(
    String pbfPath,
    BoundsDto bounds,
    String outPath,
  );
  void cancelImport();
  Future<rust.RouteGraphInfoDto> graphInfo(String path);
  void releaseGraph(String path);
  Future<rust.RouteDto> computeOffline(
    String graphPath,
    rust.GeoPointDto from,
    rust.GeoPointDto to,
    rust.TravelModeDto mode,
  );
  String onlineRequestPath(rust.GeoPointDto from, rust.GeoPointDto to);
  Future<rust.RouteDto> parseOnline(String json, rust.TravelModeDto mode);
  Future<List<rust.RouteRegionDto>> regionsCovering(
    String indexPath,
    BoundsDto bounds,
  );

  /// 範圍可匯入時回傳 null，否則回傳錯誤碼。
  String? checkBounds(BoundsDto bounds);
  void navStart(rust.RouteDto route, double arriveRadiusM, double offRouteM);
  rust.NavProgressDto? navUpdate(double lat, double lon, double? accuracyM);
  void navStop();
  List<rust.GeoPointDto> simplify(List<rust.GeoPointDto> points, int max);
}

/// 透過 flutter_rust_bridge 呼叫 core/nextak-ffi。
class RustRouteBridge implements RouteBridge {
  const RustRouteBridge();

  @override
  Stream<rust.RouteImportEventDto> importPbf(
    String pbfPath,
    BoundsDto bounds,
    String outPath,
  ) => rust.routeImportPbf(pbfPath: pbfPath, bounds: bounds, outPath: outPath);

  @override
  void cancelImport() => rust.routeImportCancel();

  @override
  Future<rust.RouteGraphInfoDto> graphInfo(String path) =>
      rust.routeGraphInfo(path: path);

  @override
  void releaseGraph(String path) => rust.routeGraphRelease(path: path);

  @override
  Future<rust.RouteDto> computeOffline(
    String graphPath,
    rust.GeoPointDto from,
    rust.GeoPointDto to,
    rust.TravelModeDto mode,
  ) => rust.routeComputeOffline(
    graphPath: graphPath,
    from: from,
    to: to,
    mode: mode,
  );

  @override
  String onlineRequestPath(rust.GeoPointDto from, rust.GeoPointDto to) =>
      rust.routeOnlineRequestPath(from: from, to: to);

  @override
  Future<rust.RouteDto> parseOnline(String json, rust.TravelModeDto mode) =>
      rust.routeParseOnline(json: json, mode: mode);

  @override
  Future<List<rust.RouteRegionDto>> regionsCovering(
    String indexPath,
    BoundsDto bounds,
  ) => rust.routeRegionsCovering(indexPath: indexPath, bounds: bounds);

  @override
  String? checkBounds(BoundsDto bounds) =>
      rust.routeCheckBounds(bounds: bounds);

  @override
  void navStart(rust.RouteDto route, double arriveRadiusM, double offRouteM) =>
      rust.navStart(
        route: route,
        arriveRadiusM: arriveRadiusM,
        offRouteM: offRouteM,
      );

  @override
  rust.NavProgressDto? navUpdate(double lat, double lon, double? accuracyM) =>
      rust.navUpdate(lat: lat, lon: lon, accuracyM: accuracyM);

  @override
  void navStop() => rust.navStop();

  @override
  List<rust.GeoPointDto> simplify(List<rust.GeoPointDto> points, int max) =>
      rust.routeSimplify(points: points, maxPoints: max);
}

/// 從例外訊息取出穩定錯誤碼（`ROUTE_*`）。
String? routeErrorCode(Object error) {
  final m = RegExp(r'ROUTE_[A-Z_]+').firstMatch(error.toString());
  return m?.group(0);
}
