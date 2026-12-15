import '../l10n/app_localizations.dart';

/// 路線錯誤碼 → 在地化訊息（ADR-017）。
String routeErrorMessage(AppLocalizations t, String code) {
  return switch (code) {
    'ROUTE_NO_LOCATION' => t.errRouteNoLocation,
    'ROUTE_NO_DATA' => t.errRouteNoData,
    'ROUTE_NO_ROAD_NEAR' => t.errRouteNoRoadNear,
    'ROUTE_NOT_FOUND' => t.errRouteNotFound,
    'ROUTE_ONLINE_FAILED' => t.errRouteOnlineFailed,
    'ROUTE_ONLINE_NO_ROUTE' => t.errRouteOnlineNoRoute,
    'ROUTE_ONLINE_INVALID' => t.errRouteOnlineInvalid,
    'ROUTE_AREA_TOO_LARGE' => t.errRouteAreaTooLarge,
    'ROUTE_EMPTY_AREA' => t.errRouteEmptyArea,
    'ROUTE_NO_REGION' => t.errRouteNoRegion,
    'ROUTE_DOWNLOAD_FAILED' => t.errRouteDownloadFailed,
    'ROUTE_CANCELLED' => t.errRouteCancelled,
    'ROUTE_PBF_INVALID' => t.errRoutePbfInvalid,
    'ROUTE_DATA_INVALID' => t.errRouteDataInvalid,
    'ROUTE_IO' => t.errRouteIo,
    _ => t.errRouteGeneric(code),
  };
}
