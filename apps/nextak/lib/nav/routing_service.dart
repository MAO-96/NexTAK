import 'dart:async';

import 'package:http/http.dart' as http;

import '../map/offline/raster_downloader.dart' show nextakUserAgent;
import 'nav_settings.dart';
import 'route_bridge.dart';
import 'routing_data.dart';

/// 算路失敗（`code` 為 `ROUTE_*` 錯誤碼）。
class RoutingException implements Exception {
  const RoutingException(this.code);
  final String code;

  @override
  String toString() => 'RoutingException($code)';
}

/// 決定用離線道路資料或線上服務算路。
///
/// - 有涵蓋起終點的離線區域就用離線（免網路、免費、不占用公益服務）。
/// - 沒有時，若設定允許，改用線上 OSRM 相容服務；請求間隔至少 [minOnlineInterval]
///   （公益服務條款：每秒最多 1 次），並送出可辨識的 User-Agent。
class RoutingService {
  RoutingService({
    required this.bridge,
    required this.data,
    http.Client? client,
    DateTime Function()? clock,
  }) : _client = client ?? http.Client(),
       _clock = clock ?? DateTime.now;

  static const minOnlineInterval = Duration(milliseconds: 1100);
  static const onlineTimeout = Duration(seconds: 20);

  final RouteBridge bridge;
  final RoutingDataController data;
  final http.Client _client;
  final DateTime Function() _clock;
  DateTime? _lastOnline;

  Future<RouteDto> plan(
    GeoPointDto from,
    GeoPointDto to,
    TravelModeDto mode,
    NavSettings settings,
  ) async {
    final area = data.areaFor(from.lat, from.lon, to.lat, to.lon);
    if (area != null) {
      try {
        return await bridge.computeOffline(data.pathOf(area), from, to, mode);
      } catch (e) {
        final code = routeErrorCode(e) ?? 'ROUTE_NOT_FOUND';
        // 離線資料找不到路（例如道路被裁切）時，允許的話改試線上。
        if (settings.source == RoutingSource.offlineOnly ||
            code == 'ROUTE_DATA_INVALID') {
          throw RoutingException(code);
        }
      }
    }
    if (settings.source == RoutingSource.offlineOnly) {
      throw const RoutingException('ROUTE_NO_DATA');
    }
    return _online(from, to, mode, settings);
  }

  Future<RouteDto> _online(
    GeoPointDto from,
    GeoPointDto to,
    TravelModeDto mode,
    NavSettings settings,
  ) async {
    final last = _lastOnline;
    if (last != null) {
      final wait = minOnlineInterval - _clock().difference(last);
      if (wait > Duration.zero) await Future<void>.delayed(wait);
    }
    _lastOnline = _clock();
    var base = mode == TravelModeDto.drive
        ? settings.onlineDriveUrl
        : settings.onlineWalkUrl;
    if (!base.endsWith('/')) base = '$base/';
    final uri = Uri.parse('$base${bridge.onlineRequestPath(from, to)}');
    if (uri.scheme != 'https' && uri.scheme != 'http') {
      throw const RoutingException('ROUTE_ONLINE_FAILED');
    }
    final http.Response r;
    try {
      r = await _client
          .get(uri, headers: {'User-Agent': nextakUserAgent})
          .timeout(onlineTimeout);
    } on TimeoutException {
      throw const RoutingException('ROUTE_ONLINE_FAILED');
    } catch (_) {
      throw const RoutingException('ROUTE_ONLINE_FAILED');
    }
    // OSRM 找不到路時回 400 並帶 code，仍交給解析器判斷。
    if (r.statusCode != 200 && r.statusCode != 400) {
      throw const RoutingException('ROUTE_ONLINE_FAILED');
    }
    try {
      return await bridge.parseOnline(r.body, mode);
    } catch (e) {
      throw RoutingException(routeErrorCode(e) ?? 'ROUTE_ONLINE_INVALID');
    }
  }
}
