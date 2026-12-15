// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'NexTAK';

  @override
  String get cotTest => 'CoT test';

  @override
  String get cotRoundtripOk => 'CoT round trip succeeded';

  @override
  String get cotMismatch => 'Decoded result differs from the original';

  @override
  String errorWithMessage(String message) {
    return 'Error: $message';
  }

  @override
  String get mapUnsupported =>
      'Maps are not supported on this platform yet (see docs/PLATFORM-GAPS.md WIN-04).\nOther features still work.';

  @override
  String get basemaps => 'Base maps';

  @override
  String get importMap => 'Import map';

  @override
  String get importMapHint =>
      'ATAK map source (.xml), MBTiles, PMTiles or a ZIP map package / Data Package';

  @override
  String importDone(int count) {
    return 'Imported $count map(s)';
  }

  @override
  String get delete => 'Delete';

  @override
  String get cancel => 'Cancel';

  @override
  String deleteMapConfirm(String name) {
    return 'Delete \"$name\"? Its offline file is removed too.';
  }

  @override
  String get builtIn => 'Built-in';

  @override
  String get sourceOnline => 'Online source';

  @override
  String get sourceOfflineFile => 'Offline file';

  @override
  String zoomRange(int min, int max) {
    return 'Zoom $min–$max';
  }

  @override
  String get offlineMaps => 'Offline maps';

  @override
  String get downloadArea => 'Download this area';

  @override
  String get downloadAreaHint =>
      'Move the map to the area you need first, then choose the quality (zoom levels).';

  @override
  String downloadSource(String name) {
    return 'Map source: $name';
  }

  @override
  String get regionName => 'Name';

  @override
  String defaultRegionName(String date) {
    return 'Area $date';
  }

  @override
  String get quality => 'Quality';

  @override
  String get qualityLow => 'Low';

  @override
  String get qualityMedium => 'Medium';

  @override
  String get qualityHigh => 'High';

  @override
  String get qualityMax => 'Maximum';

  @override
  String get qualityHelp =>
      'Higher quality shows smaller details but takes more space and time.';

  @override
  String estimate(int tiles, String size) {
    return 'About $tiles tiles, $size';
  }

  @override
  String get startDownload => 'Download';

  @override
  String get pause => 'Pause';

  @override
  String get resume => 'Resume';

  @override
  String get statusComplete => 'Complete';

  @override
  String get statusPaused => 'Paused';

  @override
  String statusDownloading(int percent) {
    return 'Downloading $percent%';
  }

  @override
  String get statusFailed => 'Failed';

  @override
  String statusTiles(int done, int total, String size) {
    return '$done / $total tiles · $size';
  }

  @override
  String statusFailedTiles(int count) {
    return '$count tiles failed; tap Resume to retry';
  }

  @override
  String get noOfflineMaps => 'No offline maps yet.';

  @override
  String get useAsBasemap => 'Show on map';

  @override
  String offlineVectorHint(String name) {
    return 'Offline areas of $name are used automatically when there is no network.';
  }

  @override
  String get offlineSourceLicense =>
      'Make sure this source\'s terms allow offline use. You are responsible for following them.';

  @override
  String get errMapOfflineForbidden =>
      'This map source does not allow offline download (OpenStreetMap / Google tile policy).';

  @override
  String get errMapOfflineLocalFile => 'This map is already an offline file.';

  @override
  String get errMapOfflineUnavailable =>
      'Offline download is not available on this platform.';

  @override
  String get errMapOfflineInvalidZoom =>
      'The lowest zoom must not be higher than the highest zoom.';

  @override
  String errMapOfflineTooManyTiles(int max) {
    return 'Too many tiles (limit $max per download). Zoom in, lower the quality, or split the area into several downloads.';
  }

  @override
  String get errMapOfflineSizeExceeded =>
      'Stopped: passed 50 MB, the OpenFreeMap limit per download. Delete it and choose a smaller area.';

  @override
  String get errMapInvalidXml => 'The file is not valid XML.';

  @override
  String get errMapNotMapSource => 'This XML is not an ATAK map source.';

  @override
  String get errMapMissingElement =>
      'The map source is missing a required field.';

  @override
  String get errMapUnsupportedSource =>
      'This kind of map source is not supported yet.';

  @override
  String get errMapUnsupportedCrs =>
      'Only Web Mercator (EPSG:3857) map sources are supported.';

  @override
  String get errMapInvalidValue => 'The map source contains an invalid value.';

  @override
  String get errMapInvalidMbtiles => 'Not a valid MBTiles file.';

  @override
  String get errMapInvalidPmtiles => 'Not a valid PMTiles (v3) file.';

  @override
  String get errMapInvalidPackage => 'Not a valid ZIP map package.';

  @override
  String get errMapEmptyPackage => 'The package contains no map files.';

  @override
  String get errMapVectorPackage =>
      'Vector tile packages are not supported yet. Use raster (PNG / JPEG / WebP) MBTiles or PMTiles.';

  @override
  String get errMapUnknownFileType => 'Unsupported file type.';

  @override
  String errMapGeneric(String detail) {
    return 'Map file error: $detail';
  }
}
