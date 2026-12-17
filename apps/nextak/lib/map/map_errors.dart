import '../l10n/app_localizations.dart';
import 'basemap_store.dart';
import 'map_data_bridge.dart';
import 'offline/offline_controller.dart';

/// 錯誤碼 → 在地化訊息（ADR-017：核心只回傳錯誤碼）。
String mapErrorMessage(AppLocalizations t, Object error) {
  final code = error is MapImportException
      ? error.code
      : error is StateError
      ? error.message
      : mapDataErrorCode(error);
  return switch (code) {
    'MAPDATA_INVALID_XML' => t.errMapInvalidXml,
    'MAPDATA_NOT_MAP_SOURCE' => t.errMapNotMapSource,
    'MAPDATA_MISSING_ELEMENT' => t.errMapMissingElement,
    'MAPDATA_UNSUPPORTED_SOURCE' => t.errMapUnsupportedSource,
    'MAPDATA_UNSUPPORTED_CRS' => t.errMapUnsupportedCrs,
    'MAPDATA_INVALID_VALUE' => t.errMapInvalidValue,
    'MAPDATA_INVALID_MBTILES' => t.errMapInvalidMbtiles,
    'MAPDATA_INVALID_PMTILES' => t.errMapInvalidPmtiles,
    'MAPDATA_INVALID_PACKAGE' => t.errMapInvalidPackage,
    'MAPDATA_EMPTY_PACKAGE' => t.errMapEmptyPackage,
    'MAP_VECTOR_PACKAGE_UNSUPPORTED' => t.errMapVectorPackage,
    'MAP_UNKNOWN_FILE_TYPE' => t.errMapUnknownFileType,
    'MAP_URL_FAILED' => t.errMapUrlFailed,
    'MAP_URL_TOO_LARGE' => t.errMapUrlTooLarge,
    'MAP_OFFLINE_FORBIDDEN' => t.errMapOfflineForbidden,
    'MAP_OFFLINE_LOCAL_FILE' => t.errMapOfflineLocalFile,
    'MAP_OFFLINE_UNAVAILABLE' => t.errMapOfflineUnavailable,
    'MAP_OFFLINE_INVALID_ZOOM' => t.errMapOfflineInvalidZoom,
    'MAP_OFFLINE_TOO_MANY_TILES' => t.errMapOfflineTooManyTiles(
      OfflineController.rasterMaxTiles,
    ),
    'MAP_OFFLINE_SIZE_EXCEEDED' => t.errMapOfflineSizeExceeded,
    _ => t.errMapGeneric(code ?? error.toString()),
  };
}
