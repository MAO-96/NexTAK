// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'NexTAK';

  @override
  String get cotTest => 'CoT 測試';

  @override
  String get cotRoundtripOk => 'CoT 往返成功';

  @override
  String get cotMismatch => '解碼結果與原始資料不一致';

  @override
  String errorWithMessage(String message) {
    return '錯誤：$message';
  }

  @override
  String get mapUnsupported =>
      '此平台尚未支援地圖（見 docs/PLATFORM-GAPS.md WIN-04）。\n其他功能仍可使用。';

  @override
  String get basemaps => '底圖';

  @override
  String get importMap => '匯入地圖';

  @override
  String get importMapHint =>
      'ATAK 地圖來源（.xml）、MBTiles、PMTiles，或 ZIP 地圖包／Data Package';

  @override
  String importDone(int count) {
    return '已匯入 $count 個地圖';
  }

  @override
  String get delete => '刪除';

  @override
  String get cancel => '取消';

  @override
  String deleteMapConfirm(String name) {
    return '刪除「$name」？離線檔案也會一併刪除。';
  }

  @override
  String get builtIn => '內建';

  @override
  String get sourceOnline => '線上圖源';

  @override
  String get sourceOfflineFile => '離線檔案';

  @override
  String zoomRange(int min, int max) {
    return '縮放層級 $min–$max';
  }

  @override
  String get offlineMaps => '離線地圖';

  @override
  String get downloadArea => '下載目前畫面區域';

  @override
  String get downloadAreaHint => '先把地圖移到要下載的範圍，再選擇畫質（縮放層級）。';

  @override
  String downloadSource(String name) {
    return '圖源：$name';
  }

  @override
  String get regionName => '名稱';

  @override
  String defaultRegionName(String date) {
    return '區域 $date';
  }

  @override
  String get quality => '畫質';

  @override
  String get qualityLow => '低';

  @override
  String get qualityMedium => '中';

  @override
  String get qualityHigh => '高';

  @override
  String get qualityMax => '最高';

  @override
  String get qualityHelp => '畫質越高，細節越清楚，但檔案越大、下載越久。';

  @override
  String estimate(int tiles, String size) {
    return '約 $tiles 張圖磚，$size';
  }

  @override
  String get startDownload => '開始下載';

  @override
  String get pause => '暫停';

  @override
  String get resume => '繼續';

  @override
  String get statusComplete => '已完成';

  @override
  String get statusPaused => '已暫停';

  @override
  String statusDownloading(int percent) {
    return '下載中 $percent%';
  }

  @override
  String get statusFailed => '失敗';

  @override
  String statusTiles(int done, int total, String size) {
    return '$done / $total 張 · $size';
  }

  @override
  String statusFailedTiles(int count) {
    return '$count 張失敗，按「繼續」重試';
  }

  @override
  String get noOfflineMaps => '尚無離線地圖。';

  @override
  String get useAsBasemap => '在地圖上顯示';

  @override
  String offlineVectorHint(String name) {
    return '$name 的離線區域在沒有網路時會自動使用。';
  }

  @override
  String get offlineSourceLicense => '請確認此圖源的使用條款允許離線使用，遵守條款是使用者的責任。';

  @override
  String get errMapOfflineForbidden => '此圖源不允許離線下載（OpenStreetMap／Google 圖磚政策）。';

  @override
  String get errMapOfflineLocalFile => '此地圖本身就是離線檔案，不需要下載。';

  @override
  String get errMapOfflineUnavailable => '此平台不支援離線下載。';

  @override
  String get errMapOfflineInvalidZoom => '最低縮放層級不能高於最高縮放層級。';

  @override
  String errMapOfflineTooManyTiles(int max) {
    return '圖磚太多（單次上限 $max 張）。請放大地圖縮小範圍、降低畫質，或分成幾次下載。';
  }

  @override
  String get errMapOfflineSizeExceeded =>
      '已停止：超過 OpenFreeMap 單次 50 MB 上限。請刪除後選較小範圍重新下載。';

  @override
  String get errMapInvalidXml => '檔案不是有效的 XML。';

  @override
  String get errMapNotMapSource => '這個 XML 不是 ATAK 地圖來源。';

  @override
  String get errMapMissingElement => '地圖來源缺少必要欄位。';

  @override
  String get errMapUnsupportedSource => '尚未支援這種地圖來源。';

  @override
  String get errMapUnsupportedCrs => '目前只支援 Web Mercator（EPSG:3857）座標系的地圖來源。';

  @override
  String get errMapInvalidValue => '地圖來源含有無效的數值。';

  @override
  String get errMapInvalidMbtiles => '不是有效的 MBTiles 檔案。';

  @override
  String get errMapInvalidPmtiles => '不是有效的 PMTiles（v3）檔案。';

  @override
  String get errMapInvalidPackage => '不是有效的 ZIP 地圖包。';

  @override
  String get errMapEmptyPackage => '地圖包內沒有地圖檔案。';

  @override
  String get errMapVectorPackage =>
      '尚未支援向量圖資包，請使用點陣（PNG／JPEG／WebP）的 MBTiles 或 PMTiles。';

  @override
  String get errMapUnknownFileType => '不支援的檔案類型。';

  @override
  String errMapGeneric(String detail) {
    return '地圖檔案錯誤：$detail';
  }
}

/// The translations for Chinese, using the Han script (`zh_Hant`).
class AppLocalizationsZhHant extends AppLocalizationsZh {
  AppLocalizationsZhHant() : super('zh_Hant');

  @override
  String get appTitle => 'NexTAK';

  @override
  String get cotTest => 'CoT 測試';

  @override
  String get cotRoundtripOk => 'CoT 往返成功';

  @override
  String get cotMismatch => '解碼結果與原始資料不一致';

  @override
  String errorWithMessage(String message) {
    return '錯誤：$message';
  }

  @override
  String get mapUnsupported =>
      '此平台尚未支援地圖（見 docs/PLATFORM-GAPS.md WIN-04）。\n其他功能仍可使用。';

  @override
  String get basemaps => '底圖';

  @override
  String get importMap => '匯入地圖';

  @override
  String get importMapHint =>
      'ATAK 地圖來源（.xml）、MBTiles、PMTiles，或 ZIP 地圖包／Data Package';

  @override
  String importDone(int count) {
    return '已匯入 $count 個地圖';
  }

  @override
  String get delete => '刪除';

  @override
  String get cancel => '取消';

  @override
  String deleteMapConfirm(String name) {
    return '刪除「$name」？離線檔案也會一併刪除。';
  }

  @override
  String get builtIn => '內建';

  @override
  String get sourceOnline => '線上圖源';

  @override
  String get sourceOfflineFile => '離線檔案';

  @override
  String zoomRange(int min, int max) {
    return '縮放層級 $min–$max';
  }

  @override
  String get offlineMaps => '離線地圖';

  @override
  String get downloadArea => '下載目前畫面區域';

  @override
  String get downloadAreaHint => '先把地圖移到要下載的範圍，再選擇畫質（縮放層級）。';

  @override
  String downloadSource(String name) {
    return '圖源：$name';
  }

  @override
  String get regionName => '名稱';

  @override
  String defaultRegionName(String date) {
    return '區域 $date';
  }

  @override
  String get quality => '畫質';

  @override
  String get qualityLow => '低';

  @override
  String get qualityMedium => '中';

  @override
  String get qualityHigh => '高';

  @override
  String get qualityMax => '最高';

  @override
  String get qualityHelp => '畫質越高，細節越清楚，但檔案越大、下載越久。';

  @override
  String estimate(int tiles, String size) {
    return '約 $tiles 張圖磚，$size';
  }

  @override
  String get startDownload => '開始下載';

  @override
  String get pause => '暫停';

  @override
  String get resume => '繼續';

  @override
  String get statusComplete => '已完成';

  @override
  String get statusPaused => '已暫停';

  @override
  String statusDownloading(int percent) {
    return '下載中 $percent%';
  }

  @override
  String get statusFailed => '失敗';

  @override
  String statusTiles(int done, int total, String size) {
    return '$done / $total 張 · $size';
  }

  @override
  String statusFailedTiles(int count) {
    return '$count 張失敗，按「繼續」重試';
  }

  @override
  String get noOfflineMaps => '尚無離線地圖。';

  @override
  String get useAsBasemap => '在地圖上顯示';

  @override
  String offlineVectorHint(String name) {
    return '$name 的離線區域在沒有網路時會自動使用。';
  }

  @override
  String get offlineSourceLicense => '請確認此圖源的使用條款允許離線使用，遵守條款是使用者的責任。';

  @override
  String get errMapOfflineForbidden => '此圖源不允許離線下載（OpenStreetMap／Google 圖磚政策）。';

  @override
  String get errMapOfflineLocalFile => '此地圖本身就是離線檔案，不需要下載。';

  @override
  String get errMapOfflineUnavailable => '此平台不支援離線下載。';

  @override
  String get errMapOfflineInvalidZoom => '最低縮放層級不能高於最高縮放層級。';

  @override
  String errMapOfflineTooManyTiles(int max) {
    return '圖磚太多（單次上限 $max 張）。請放大地圖縮小範圍、降低畫質，或分成幾次下載。';
  }

  @override
  String get errMapOfflineSizeExceeded =>
      '已停止：超過 OpenFreeMap 單次 50 MB 上限。請刪除後選較小範圍重新下載。';

  @override
  String get errMapInvalidXml => '檔案不是有效的 XML。';

  @override
  String get errMapNotMapSource => '這個 XML 不是 ATAK 地圖來源。';

  @override
  String get errMapMissingElement => '地圖來源缺少必要欄位。';

  @override
  String get errMapUnsupportedSource => '尚未支援這種地圖來源。';

  @override
  String get errMapUnsupportedCrs => '目前只支援 Web Mercator（EPSG:3857）座標系的地圖來源。';

  @override
  String get errMapInvalidValue => '地圖來源含有無效的數值。';

  @override
  String get errMapInvalidMbtiles => '不是有效的 MBTiles 檔案。';

  @override
  String get errMapInvalidPmtiles => '不是有效的 PMTiles（v3）檔案。';

  @override
  String get errMapInvalidPackage => '不是有效的 ZIP 地圖包。';

  @override
  String get errMapEmptyPackage => '地圖包內沒有地圖檔案。';

  @override
  String get errMapVectorPackage =>
      '尚未支援向量圖資包，請使用點陣（PNG／JPEG／WebP）的 MBTiles 或 PMTiles。';

  @override
  String get errMapUnknownFileType => '不支援的檔案類型。';

  @override
  String errMapGeneric(String detail) {
    return '地圖檔案錯誤：$detail';
  }
}
