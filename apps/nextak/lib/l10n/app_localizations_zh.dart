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
    return '沒有網路時，離線區域會在下載時使用的底圖上自動使用（$name）。';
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

  @override
  String get takServer => 'TAK Server';

  @override
  String get takHost => '伺服器位址';

  @override
  String get takPort => '埠';

  @override
  String get takUseTls => 'TLS（憑證）';

  @override
  String get takPlainWarning => '明文 TCP 沒有加密，只能在測試網路使用。';

  @override
  String get takVerifyHostname => '比對伺服器名稱';

  @override
  String get takVerifyHostnameHint => '伺服器憑證只含 IP 或其他名稱時關閉；仍會驗證 CA。';

  @override
  String get takCallsign => '呼號';

  @override
  String get takImportPackage => '匯入資料包（.zip）';

  @override
  String get takImportClientCert => '匯入使用者憑證（.p12）';

  @override
  String get takImportCa => '匯入伺服器 CA（truststore .p12 或 .pem）';

  @override
  String takClientCertOk(String subject) {
    return '使用者憑證：$subject';
  }

  @override
  String get takClientCertMissing => '尚未匯入使用者憑證';

  @override
  String takCaOk(int count) {
    return '伺服器 CA：$count 張憑證';
  }

  @override
  String get takCaMissing => '尚未匯入伺服器 CA';

  @override
  String takPasswordFor(String name) {
    return '$name 的密碼';
  }

  @override
  String get takPassword => '密碼';

  @override
  String get ok => '確定';

  @override
  String get takPackageImported => '已匯入資料包';

  @override
  String get takNeedsEnrollment =>
      '此資料包要求以帳號密碼註冊憑證，NexTAK 尚未支援。請向伺服器管理者索取含使用者憑證（.p12）的資料包。';

  @override
  String get takQuicUnsupported => '資料包指定 QUIC，NexTAK 尚未支援，改用 TLS 串流；請確認埠號。';

  @override
  String get takConnect => '連線';

  @override
  String get takDisconnect => '中斷連線';

  @override
  String get takStatusIdle => '未連線';

  @override
  String get takStatusConnecting => '連線中…';

  @override
  String get takStatusConnected => '已連線';

  @override
  String get takStatusRetrying => '連線中斷，重新連線中…';

  @override
  String takServerVersion(String version) {
    return '伺服器版本：$version';
  }

  @override
  String takUnitsOnMap(int count) {
    return '地圖上 $count 個單位';
  }

  @override
  String get takLocationDenied => '未取得定位權限，其他人看不到你的位置。';

  @override
  String get takLocationOff => '定位已關閉，其他人看不到你的位置。';

  @override
  String get takForegroundOnly => '只在 NexTAK 開啟時回報位置。';

  @override
  String get takBackgroundOn => 'NexTAK 在背景也會持續回報位置、接收訊息（通知列會顯示）。';

  @override
  String get bgChannelName => '背景連線';

  @override
  String get bgNotificationTitle => 'NexTAK 正在背景運作';

  @override
  String get bgNotificationTak => '已連線 TAK Server：持續回報位置、接收訊息。';

  @override
  String get bgNotificationMesh => '已連線 Meshtastic 電台：持續回報位置、接收訊息。';

  @override
  String get bgNotificationBoth =>
      '已連線 TAK Server 與 Meshtastic 電台：持續回報位置、接收訊息。';

  @override
  String get chat => '聊天';

  @override
  String get chatAllRooms => '所有聊天室';

  @override
  String get chatHint => '訊息';

  @override
  String get chatSend => '送出';

  @override
  String get chatNotConnected => '連上 TAK Server 才能聊天。';

  @override
  String get chatEmpty => '還沒有訊息';

  @override
  String chatDirectWith(String callsign) {
    return '私訊：$callsign';
  }

  @override
  String get errTakConfigInvalid => '請輸入伺服器位址與埠。';

  @override
  String get errTakNoClientCert => '請先匯入使用者憑證。';

  @override
  String get errTakNoCa => '請先匯入伺服器 CA。';

  @override
  String get errTakPackageInvalid => '不是有效的資料包。';

  @override
  String get errTakPackageNoServer => '資料包內沒有伺服器設定或憑證。';

  @override
  String get errTlsClientCertUnreadable => '無法開啟使用者憑證：密碼錯誤或格式不支援。';

  @override
  String get errTlsClientCertNoKey => '此檔案沒有私鑰，不是使用者憑證。';

  @override
  String get errTlsCaUnreadable => '無法開啟伺服器 CA：密碼錯誤或格式不支援。';

  @override
  String get errTlsCaEmpty => 'CA 檔內沒有憑證。';

  @override
  String get errTlsServerUntrusted => '伺服器憑證不是由匯入的 CA 簽發。';

  @override
  String get errTlsServerNameMismatch => '伺服器名稱與憑證不符。可關閉「比對伺服器名稱」，或改用憑證上的名稱。';

  @override
  String get errTlsServerCertExpired => '伺服器憑證已過期或尚未生效，請檢查本機時間。';

  @override
  String get errTlsClientCertRejected => '伺服器拒絕使用者憑證，可能已撤銷、過期或屬於其他伺服器。';

  @override
  String get errTlsHandshake => 'TLS 交握失敗。';

  @override
  String get errNetResolve => '找不到伺服器位址。';

  @override
  String get errNetConnect => '無法連上伺服器，請檢查位址、埠與網路。';

  @override
  String get errNetTimeout => '連線逾時。';

  @override
  String get errNetClosed => '伺服器關閉了連線。';

  @override
  String get errNetIo => '連線中斷。';

  @override
  String errTakGeneric(String code) {
    return 'TAK 錯誤：$code';
  }

  @override
  String get meshRadio => 'Meshtastic 電台';

  @override
  String get meshUnsupported =>
      '此版本不含 Meshtastic 功能（見 docs/PLATFORM-GAPS.md IOS-08）。';

  @override
  String get meshScan => '搜尋電台';

  @override
  String get meshScanning => '正在搜尋 Meshtastic 電台…';

  @override
  String get meshNoRadios => '尚未找到電台。請打開電台，並先在 Meshtastic App 中斷連線。';

  @override
  String get meshOneClientHint => '一台電台同時只能連一個藍牙 App，請先在 Meshtastic App 中斷連線。';

  @override
  String get meshConnect => '連線';

  @override
  String get meshDisconnect => '中斷連線';

  @override
  String get meshReconnect => '重新連線';

  @override
  String get meshStatusIdle => '未連線';

  @override
  String get meshStatusConnecting => '連線中…';

  @override
  String get meshStatusHandshaking => '讀取電台設定中…';

  @override
  String get meshStatusReady => '已連線';

  @override
  String get meshStatusReconnecting => '連線中斷，重試中…';

  @override
  String meshFirmware(String version) {
    return '韌體 $version';
  }

  @override
  String meshTakVersion(int version) {
    return 'TAK 封包：V$version';
  }

  @override
  String get meshRegion => 'LoRa 區域';

  @override
  String get meshRegionUnset => '尚未設定區域：選擇前電台不會發射。';

  @override
  String get meshRegionHint => '請確認區域與功率符合當地法規。';

  @override
  String get meshDeviceRole => '電台角色';

  @override
  String get meshRoleClient => '一般（預設）';

  @override
  String get meshRoleClientMute => '一般，不轉發';

  @override
  String get meshRoleTak => 'TAK（有 ATAK 隊友時）';

  @override
  String get meshRoleTakTracker => 'TAK 追蹤器（車輛、信標）';

  @override
  String get meshRoleHint => '更改角色後電台會重新開機。TAK 角色會一併寫入你的隊伍色與職務。';

  @override
  String get meshReportInterval => '位置廣播間隔';

  @override
  String meshIntervalSeconds(int count) {
    return '$count 秒';
  }

  @override
  String meshIntervalMinutes(int count) {
    return '$count 分鐘';
  }

  @override
  String get meshReportHint => '間隔越短，越佔用頻道也越耗電。';

  @override
  String meshPreset(String preset) {
    return '調變預設值：$preset';
  }

  @override
  String meshChannel(String name) {
    return '頻道：$name';
  }

  @override
  String get meshChannelDefault => '（預設）';

  @override
  String get meshPublicKeyWarning => '此頻道使用公開的預設金鑰：同頻道任何人都看得到你的位置與訊息。';

  @override
  String get meshJoinChannel => '加入頻道';

  @override
  String get meshScanQr => '掃描 QR code';

  @override
  String get meshQrFromImage => '從圖片讀取 QR code';

  @override
  String get meshPasteUrl => '貼上頻道網址';

  @override
  String get meshNoQr => '圖片中找不到 QR code。';

  @override
  String get meshJoinConfirmTitle => '加入這個頻道？';

  @override
  String get meshJoinReplace => '取代';

  @override
  String get meshJoinAdd => '加入為次要頻道';

  @override
  String meshJoinLoraWarning(String region, String preset) {
    return '「取代」會把電台 LoRa 設定改成 $region $preset，否則聽不到對方。';
  }

  @override
  String get meshWritten => '已寫入電台，電台可能會重新開機並自動重連。';

  @override
  String get meshShareChannel => '分享頻道';

  @override
  String get meshShareHint => '網址含頻道金鑰，只給隊友看，避免被拍照。';

  @override
  String get meshCopy => '複製網址';

  @override
  String get meshCopied => '已複製';

  @override
  String get meshSetName => '把電台名稱設成我的呼號';

  @override
  String meshNodes(int count) {
    return 'Mesh 節點（$count）';
  }

  @override
  String meshHops(int count) {
    return '$count 跳';
  }

  @override
  String meshUndecodable(int count) {
    return '收到 $count 個無法解讀的 TAK 封包';
  }

  @override
  String get errMeshNotReady => '電台尚未連線完成。';

  @override
  String get errMeshChannelUrlInvalid => '不是有效的 Meshtastic 頻道網址。';

  @override
  String get errMeshNoFreeChannel => '電台沒有空的頻道位置，請改用「取代」。';

  @override
  String get errMeshTooLarge => '內容太長，Mesh 單則上限 200 位元組。';

  @override
  String get errBleOff => '藍牙未開啟。';

  @override
  String get errBleUnsupported => '此裝置不支援藍牙低功耗（BLE）。';

  @override
  String get errBlePermissionDenied => '未取得藍牙權限。';

  @override
  String get errBleConnectFailed => '無法連線到電台，請確認沒有其他 App 正連著它。';

  @override
  String get errBleConnectionLost => '與電台的連線中斷。';

  @override
  String get errBleScanFailed => '藍牙搜尋失敗。';

  @override
  String errMeshGeneric(String code) {
    return 'Mesh 錯誤：$code';
  }

  @override
  String get navigation => '導航';

  @override
  String get navHere => '導航到這裡';

  @override
  String get navModeDrive => '開車';

  @override
  String get navModeWalk => '步行';

  @override
  String get navPlanning => '規劃路線中…';

  @override
  String get navStart => '開始導航';

  @override
  String get navStop => '結束導航';

  @override
  String get navClose => '關閉';

  @override
  String get navArrivedTitle => '已抵達目的地';

  @override
  String navSummary(String distance, String duration) {
    return '$distance · $duration';
  }

  @override
  String navEta(String time) {
    return '預計 $time 抵達';
  }

  @override
  String get navSourceOffline => '離線道路資料';

  @override
  String get navSourceOnline => '線上路線';

  @override
  String get navSharing => '已分享給隊友';

  @override
  String get navShareToggle => '分享路線與預計抵達時間給隊友';

  @override
  String get navShareHint => '經 TAK Server 與 Mesh 送出；ATAK 使用者看到的是一條路線。';

  @override
  String get navAutoRemove => '抵達或結束導航後，從隊友地圖撤除路線';

  @override
  String get navArriveRadius => '抵達判定距離';

  @override
  String get navVoice => '語音提示';

  @override
  String get navOfflineOnly => '只用離線道路資料';

  @override
  String get navOfflineOnlyHint => '即使沒有涵蓋路線的離線道路資料，也不使用線上路線服務。';

  @override
  String get navLongPressHint => '提示：在地圖任一處長按，可直接導航過去或放標記。';

  @override
  String get navRerouted => '已重新規劃路線';

  @override
  String get navArrived => '已抵達目的地';

  @override
  String get navActionDepart => '出發';

  @override
  String get navActionArrive => '抵達目的地';

  @override
  String navActionRoundabout(int exit) {
    return '在圓環從第 $exit 個出口離開';
  }

  @override
  String get navActionRampOn => '駛入匝道';

  @override
  String get navActionRampOff => '駛離出口匝道';

  @override
  String get navActionMerge => '匯入主線';

  @override
  String get navActionKeepLeft => '靠左';

  @override
  String get navActionKeepRight => '靠右';

  @override
  String get navActionContinue => '直行';

  @override
  String get navActionSlightLeft => '稍微向左';

  @override
  String get navActionLeft => '左轉';

  @override
  String get navActionSharpLeft => '向左急轉';

  @override
  String get navActionSlightRight => '稍微向右';

  @override
  String get navActionRight => '右轉';

  @override
  String get navActionSharpRight => '向右急轉';

  @override
  String get navActionUTurn => '迴轉';

  @override
  String navOnto(String action, String road) {
    return '$action進入$road';
  }

  @override
  String navInDistance(String distance, String instruction) {
    return '$distance後$instruction';
  }

  @override
  String distanceMeters(int meters) {
    return '$meters 公尺';
  }

  @override
  String distanceKm(String km) {
    return '$km 公里';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes 分';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours 小時 $minutes 分';
  }

  @override
  String teamRouteInfo(String name, String time, String distance) {
    return '$name：預計 $time 抵達，剩 $distance';
  }

  @override
  String teamRouteNoProgress(String name) {
    return '$name（路線）';
  }

  @override
  String get routingData => '離線道路資料';

  @override
  String get routingDataHint => '手機內的道路資料可在沒有網路時規劃開車與步行路線。';

  @override
  String get routingDownloadView => '下載目前地圖畫面的道路';

  @override
  String get routingImportPbf => '匯入 .osm.pbf 檔';

  @override
  String get routingImportPbfHint => '完全離線時使用：把手邊的 PBF 檔裁切成目前地圖畫面的範圍。';

  @override
  String get routingAreaName => '區域名稱';

  @override
  String routingDefaultName(String date) {
    return '道路 $date';
  }

  @override
  String get routingPhaseIndex => '尋找下載區域…';

  @override
  String routingPhaseDownload(String source) {
    return '下載 $source 道路資料…';
  }

  @override
  String get routingPhaseWays => '讀取道路…';

  @override
  String get routingPhaseNodes => '讀取座標…';

  @override
  String get routingPhaseBuild => '建立路線資料…';

  @override
  String routingAreaInfo(String size, String source) {
    return '$size · $source';
  }

  @override
  String get routingNoAreas => '尚未下載離線道路資料。';

  @override
  String get routingDownloadNote =>
      '手機會下載包含畫面的整個區域（例如整個國家，數百 MB），只留下畫面內的道路，其餘刪除。建議使用 Wi-Fi。';

  @override
  String routingDeleteConfirm(String name) {
    return '刪除道路資料「$name」？';
  }

  @override
  String get bgNotificationNav => '導航中：持續追蹤路線。';

  @override
  String get errRouteNoLocation => '無法取得目前位置，請開啟定位後再試。';

  @override
  String get errRouteNoData => '沒有涵蓋這條路線的離線道路資料。請下載道路資料，或關閉「只用離線道路資料」。';

  @override
  String get errRouteNoRoadNear => '起點或終點附近沒有道路。';

  @override
  String get errRouteNotFound => '找不到兩點之間的路線。';

  @override
  String get errRouteOnlineFailed => '連不上線上路線服務。';

  @override
  String get errRouteOnlineNoRoute => '線上路線服務找不到路線。';

  @override
  String get errRouteOnlineInvalid => '線上路線服務回傳的資料無效。';

  @override
  String get errRouteAreaTooLarge => '範圍太大（最多 3°×3°），請放大地圖後再試。';

  @override
  String get errRouteEmptyArea => '這個範圍內沒有道路。';

  @override
  String get errRouteNoRegion => '沒有可下載的區域涵蓋這個範圍。';

  @override
  String get errRouteDownloadFailed => '下載失敗，請檢查網路後再試。';

  @override
  String get errRouteCancelled => '已取消。';

  @override
  String get errRoutePbfInvalid => '不是有效的 .osm.pbf 檔。';

  @override
  String get errRouteDataInvalid => '道路資料檔已損壞，請刪除後重新下載。';

  @override
  String get errRouteIo => '無法在手機上讀寫道路資料。';

  @override
  String errRouteGeneric(String code) {
    return '路線錯誤（$code）';
  }

  @override
  String get aboutAndUpdates => '關於與更新';

  @override
  String updVersion(String version) {
    return '版本 $version';
  }

  @override
  String get updVersionUnknown => '版本不明';

  @override
  String get updCheckNow => '檢查更新';

  @override
  String get updChecking => '正在檢查更新…';

  @override
  String get updUpToDate => '已是最新版。';

  @override
  String get updAvailableTitle => '有新版本';

  @override
  String updAvailable(String version, String current) {
    return 'NexTAK $version 已發佈（目前是 $current）。';
  }

  @override
  String get updDownloadInstall => '下載並安裝';

  @override
  String get updLater => '稍後';

  @override
  String updDownloading(String percent) {
    return '下載中… $percent%';
  }

  @override
  String get updDownloadingUnknown => '下載中…';

  @override
  String get updInstall => '安裝';

  @override
  String get updInstalling => '請依 Android 安裝畫面完成更新，更新後 NexTAK 會重新開啟。';

  @override
  String get updNeedsPermission => '請在剛開啟的畫面允許 NexTAK 安裝應用程式，回來後再按「安裝」。';

  @override
  String get updAutoCheck => 'App 啟動時檢查更新';

  @override
  String get updAutoCheckHint => '只向 GitHub 送一個小請求；離線時失敗不會提示。';

  @override
  String updLastChecked(String time) {
    return '上次檢查：$time';
  }

  @override
  String get updReleaseNotes => '更新內容';

  @override
  String updSource(String url) {
    return '新版與原始碼：$url';
  }

  @override
  String updUnsupported(String url) {
    return 'App 內更新目前只支援 Android，請到 $url 取得新版。';
  }

  @override
  String get updLicenses => '開放原始碼授權';

  @override
  String get updErrNetwork => '連不到 GitHub，請檢查網路後再試。';

  @override
  String get updErrNoRelease => '還沒有發佈任何正式版。';

  @override
  String updErrNoCompatibleBuild(String version) {
    return '$version 版沒有適用這台裝置的安裝檔。';
  }

  @override
  String get updErrNoChecksum => '這個版本沒有提供校驗值，為了安全不安裝。';

  @override
  String get updErrDownload => '下載失敗，請檢查網路後再試。';

  @override
  String get updErrHashMismatch => '下載的檔案損壞或被竄改，已刪除，請再試一次。';

  @override
  String get updErrNotApk => '下載的檔案不是有效的 NexTAK 安裝檔。';

  @override
  String get updErrWrongPackage => '下載的檔案是別的 App，沒有安裝。';

  @override
  String get updErrNotNewer => '下載的版本沒有比目前安裝的新。';

  @override
  String updErrSignatureMismatch(String url) {
    return '目前這個 NexTAK 不是用正式發佈金鑰簽署的（例如測試版），Android 無法直接更新。請先解除安裝 NexTAK 一次，再從 $url 安裝最新版。設定與匯入的檔案會清除。';
  }

  @override
  String get updErrInstallFailed => '無法開啟 Android 安裝畫面。';

  @override
  String get settings => '設定';

  @override
  String get language => '語言';

  @override
  String get languageSystem => '跟隨系統';

  @override
  String languageSystemCurrent(String language) {
    return '跟隨系統（目前：$language）';
  }

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTraditionalChinese => '繁體中文';

  @override
  String get languageNote => '不論這裡選哪種語言，送給其他 TAK App 的回報與訊息一律使用標準英文縮寫。';

  @override
  String get errCotXml => 'CoT 訊息不是有效的 XML。';

  @override
  String get errCotMissingEvent => 'CoT 訊息缺少 <event> 元素。';

  @override
  String get errCotMissingAttribute => 'CoT 訊息缺少必要欄位。';

  @override
  String get errCotMissingPoint => 'CoT 訊息缺少位置（<point>）。';

  @override
  String get errCotInvalidValue => 'CoT 訊息含有無效的值。';

  @override
  String errCotGeneric(String code) {
    return 'CoT 錯誤：$code';
  }

  @override
  String get takTeam => '隊伍顏色';

  @override
  String get takRole => '職務';

  @override
  String get takTeamHint => 'TAK App 與 Mesh 上的隊友會看到這個顏色與職務，請與同隊使用相同顏色。';

  @override
  String get teamWhite => '白';

  @override
  String get teamYellow => '黃';

  @override
  String get teamOrange => '橘';

  @override
  String get teamMagenta => '洋紅';

  @override
  String get teamRed => '紅';

  @override
  String get teamMaroon => '栗紅';

  @override
  String get teamPurple => '紫';

  @override
  String get teamDarkBlue => '深藍';

  @override
  String get teamBlue => '藍';

  @override
  String get teamCyan => '青';

  @override
  String get teamTeal => '藍綠';

  @override
  String get teamGreen => '綠';

  @override
  String get teamDarkGreen => '深綠';

  @override
  String get teamBrown => '棕';

  @override
  String get roleTeamMember => '隊員';

  @override
  String get roleTeamLead => '小隊長';

  @override
  String get roleHq => '指揮部（HQ）';

  @override
  String get roleSniper => '狙擊手';

  @override
  String get roleMedic => '醫護兵';

  @override
  String get roleForwardObserver => '前進觀測員';

  @override
  String get roleRto => '無線電員（RTO）';

  @override
  String get roleK9 => '軍犬（K9）';

  @override
  String unitTeamRole(String team, String role) {
    return '$team・$role';
  }

  @override
  String get markerAddHere => '在這裡放標記';

  @override
  String get markerNew => '新增標記';

  @override
  String get markerEdit => '編輯標記';

  @override
  String get markerName => '名稱';

  @override
  String get markerRemarks => '備註';

  @override
  String get markerSave => '儲存';

  @override
  String get markerFriendly => '友軍';

  @override
  String get markerHostile => '敵軍';

  @override
  String get markerNeutral => '中立';

  @override
  String get markerUnknown => '不明';

  @override
  String markerDeleteConfirm(String name) {
    return '刪除「$name」？隊友地圖上的也會一起移除。';
  }

  @override
  String markerBy(String callsign) {
    return '由 $callsign 放置';
  }

  @override
  String get markerShared => '已分享給連線中的隊友';

  @override
  String get markerLocalOnly => '已存在這支手機；連上 TAK Server 或電台後會自動分享';

  @override
  String get navHereDrive => '開車到這裡';

  @override
  String get navHereWalk => '步行到這裡';

  @override
  String get exercise => '演練';

  @override
  String get exerciseCreate => '建立演練（我是裁判）';

  @override
  String get exerciseJoin => '掃描加入演練';

  @override
  String get exerciseName => '演練名稱';

  @override
  String get exerciseReviveTime => '救援時間';

  @override
  String get exerciseBleedOut => '倒地後判定陣亡';

  @override
  String get exerciseBleedOutOff => '不限時';

  @override
  String get exerciseCreateHint => '救援時間與陣亡時間全場統一。只有這台裝置能做裁判判定。';

  @override
  String get exerciseJoinQr => '加入演練 QR code';

  @override
  String get exerciseJoinQrHint => '隊員掃描加入；掃描的人不會取得裁判權限。';

  @override
  String get exerciseYouAreReferee => '你是裁判';

  @override
  String exerciseSettingsSummary(String revive, String bleed) {
    return '救援 $revive・陣亡 $bleed';
  }

  @override
  String exerciseMyState(String state) {
    return '我的狀態：$state';
  }

  @override
  String get casualtyAlive => '可行動';

  @override
  String get casualtyDowned => '倒地';

  @override
  String get casualtyReviving => '救援中';

  @override
  String get casualtyKia => '陣亡';

  @override
  String get exerciseMarkDowned => '我倒地了';

  @override
  String get exerciseMarkDownedConfirm =>
      '確定標記自己倒地？之後只能由隊友掃你的 QR code 或裁判讓你恢復。';

  @override
  String get exerciseScanRevive => '掃描救援隊友';

  @override
  String exerciseReviveStarted(String time) {
    return '開始救援：$time';
  }

  @override
  String get exerciseScanInvalid => '這不是 NexTAK 救援 QR code。';

  @override
  String get exerciseScanOther => '對方在另一場演練。';

  @override
  String get exerciseScanSelf => '不能救自己。';

  @override
  String get exerciseScanNotAlive => '你要能行動才能救人。';

  @override
  String get exerciseNotJoined => '請先加入演練。';

  @override
  String get exerciseJoinInvalid => '這不是 NexTAK 演練 QR code。';

  @override
  String get exerciseLeave => '離開演練';

  @override
  String get exerciseLeaveConfirm => '確定離開演練？本機的演練狀態會清除。';

  @override
  String get exercisePlayers => '隊員';

  @override
  String get exerciseRefDown => '判定倒地';

  @override
  String get exerciseRefKia => '判定陣亡';

  @override
  String get exerciseRefRestore => '恢復行動';

  @override
  String get exerciseLog => '紀錄';

  @override
  String get exerciseLogRevive => '掃描救援';

  @override
  String get exerciseDownedTitle => '你已倒地';

  @override
  String exerciseDownedHint(String time) {
    return '請隊友掃描這個 QR code，掃描後 $time 恢復行動。';
  }

  @override
  String exerciseBleedOutIn(String time) {
    return '$time 後判定陣亡';
  }

  @override
  String exerciseRevivingIn(String time) {
    return '$time 後恢復行動';
  }

  @override
  String get exerciseKiaHint => '只有裁判能讓你恢復行動。';

  @override
  String exerciseRescuing(String name, String time) {
    return '救援 $name：剩 $time';
  }

  @override
  String durationSeconds(int count) {
    return '$count 秒';
  }

  @override
  String get exerciseMe => '我';

  @override
  String get navLinks => '連線';

  @override
  String get navMore => '更多';

  @override
  String get markAtCrosshair => '標記';

  @override
  String get locateMe => '我的位置';

  @override
  String get view3d => '3D 檢視（OpenFreeMap Liberty 底圖顯示建物高度；也可兩指上下拖曳傾斜）';

  @override
  String get view2d => '平面檢視';

  @override
  String get locationUnavailable => '尚未取得定位。請確認定位已開啟並允許 NexTAK 使用。';

  @override
  String get devTools => '開發者工具';

  @override
  String get devToolsNote => '排查問題用的自我測試，平常不需要使用。';

  @override
  String get settingsLinks => '連線';

  @override
  String get settingsMap => '地圖';

  @override
  String get updateAvailableShort => '有新版本';

  @override
  String get meshNeedsRegionShort => '已連線，尚未設定地區';

  @override
  String get linksNote => 'TAK Server 與 Mesh 可以同時連線，兩邊的隊友都顯示在同一張地圖上。';

  @override
  String get navCenterDrive => '開車到準星位置';

  @override
  String get navCenterWalk => '步行到準星位置';

  @override
  String get navToMarker => '前往我的標記';

  @override
  String get navSettingsAndData => '導航設定與離線道路';

  @override
  String get emergency => '緊急求救';

  @override
  String get emergencyAlert911 => '求救（911）';

  @override
  String get emergencyInContact => '接敵';

  @override
  String get emergencyRingTheBell => '全體警報';

  @override
  String get emergencyGeofence => '越過警戒區';

  @override
  String get emergencyCustom => '緊急狀況';

  @override
  String get emergencyHint => '長按送出。取消前每 30 秒帶目前位置重送，ATAK 隊友也看得到。';

  @override
  String emergencyActive(String kind) {
    return '發送中：$kind';
  }

  @override
  String get emergencyCancel => '取消警報';

  @override
  String get emergencyIncoming => '隊友警報';

  @override
  String emergencyFrom(String callsign, String kind) {
    return '$callsign：$kind';
  }

  @override
  String get emergencyNoLink => '目前沒有連線，連上 TAK Server 或 Mesh 後立刻送出。';

  @override
  String get emergencyDismiss => '清除';

  @override
  String get emergencyNone => '目前沒有警報。';

  @override
  String get emergencyNotDelivered => '警報沒有送到任何網路。Mesh 需要 TAK（V2）網路，請檢查連線。';

  @override
  String get emergencyNoPosition => '位置不明';

  @override
  String get missionTitle => '任務';

  @override
  String get missionNotStarted => '尚未開始';

  @override
  String missionRunning(String remaining) {
    return '進行中，剩 $remaining';
  }

  @override
  String get missionEnded => '已結束';

  @override
  String get missionFree => '未設定時限（裁判尚未開始任務）';

  @override
  String get missionScan => '掃描任務目標';

  @override
  String get missionScores => '得分';

  @override
  String missionClaimLine(String name, String who, int points) {
    return '$name：$who（+$points）';
  }

  @override
  String get missionStart => '開始任務';

  @override
  String get missionEnd => '結束任務';

  @override
  String get missionLimit => '時限';

  @override
  String get missionObjectives => '目標（印出 QR code 放到現場）';

  @override
  String get missionAddObjective => '新增目標';

  @override
  String get missionObjectiveName => '名稱（例如：機密資料、抓到目標人物）';

  @override
  String get missionPoints => '分數';

  @override
  String get missionObjectiveQrHint =>
      '把這個 QR code 印出或顯示在目標處（抓人任務就交給被抓的人帶著），隊員掃描後取得目標。';

  @override
  String get missionRemove => '從清單移除';

  @override
  String missionClaimed(String name, int points) {
    return '取得「$name」（+$points）';
  }

  @override
  String get missionForged => '不是本場演練的有效目標';

  @override
  String get missionNotStartedYet => '任務尚未開始';

  @override
  String get missionAlreadyEnded => '任務已結束';

  @override
  String get missionAlreadyTaken => '這個目標已經被取得';

  @override
  String missionLogClaim(String name) {
    return '取得「$name」';
  }

  @override
  String get missionLogUpdate => '任務時間更新';

  @override
  String get missionNoClaims => '還沒有人取得目標';

  @override
  String get missionClaimSent => '已送出，等待裁判確認。';

  @override
  String missionPending(int count) {
    return '$count 個目標等待裁判確認';
  }

  @override
  String missionLogApply(String name) {
    return '申請「$name」';
  }

  @override
  String get importMapText => '從網址或文字匯入';

  @override
  String get importMapTextSubtitle => '貼上地圖來源或圖資包的網址，或 XML 內容';

  @override
  String get importMapTextHint => 'https://… 或 <customMapSource>…';

  @override
  String get importMapQr => '掃描地圖來源 QR code';

  @override
  String get importMapQrSubtitle => '隊友 NexTAK 分享的，或內含網址的 QR code';

  @override
  String get shareMapSource => '分享地圖來源';

  @override
  String get shareMapSourceHint => '隊友在「底圖」→「掃描地圖來源 QR code」掃這個即可加入。';

  @override
  String get shareMapSourceTooLong => '這個來源太長，放不進 QR code，請複製 XML 傳給隊友。';

  @override
  String get copyXml => '複製 XML';

  @override
  String get close => '關閉';

  @override
  String get errMapUrlFailed => '無法從這個網址下載';

  @override
  String get errMapUrlTooLarge => '這個網址的檔案太大';

  @override
  String get wipeTitle => '清除本機資料';

  @override
  String get wipeSubtitle => '手機遺失或交出前，刪除憑證與資料';

  @override
  String get wipeIntro => '刪除 NexTAK 存在這支手機上的資料，完成後關閉 App：';

  @override
  String get wipeItemTak => 'TAK Server 設定、憑證與密碼';

  @override
  String get wipeItemMesh => 'Mesh 電台設定與配對的電台';

  @override
  String get wipeItemData => '標記、演練、緊急求救與導航資料，語言與更新設定';

  @override
  String get wipeItemIdentity => '本機裝置 ID 與呼號（下次使用時隊友會看到新的裝置）';

  @override
  String get wipeIncludeMaps => '同時刪除地圖與道路資料';

  @override
  String get wipeIncludeMapsHint => '匯入的圖資、離線地圖區域與離線道路資料。不勾選則保留給下一位使用者。';

  @override
  String get wipeNote =>
      '聊天紀錄不存在手機上。已送到 TAK Server 或隊友的資料無法收回。與電台的藍牙配對請到系統設定移除。';

  @override
  String get wipeStart => '清除並關閉 App';

  @override
  String get wipeRunning => '清除中…';

  @override
  String get wipeConfirmTitle => '確定清除本機資料？';

  @override
  String get wipeConfirmKeepMaps => '將刪除憑證、密碼與所有 NexTAK 資料，保留地圖。無法復原。';

  @override
  String get wipeConfirmAll => '將刪除憑證、密碼、地圖與所有 NexTAK 資料。無法復原。';

  @override
  String get wipeContinue => '繼續';

  @override
  String get wipeFinalTitle => '最後確認';

  @override
  String get wipeFinalBody => '長按下方按鈕開始清除，完成後 App 會關閉。';

  @override
  String get wipeHold => '長按清除';

  @override
  String get keepStaleTitle => '過期單位保留時間';

  @override
  String get keepStaleHint => '久未更新的單位逐漸淡化，過期後再保留這段時間才移除';

  @override
  String durationHours(int n) {
    return '$n 小時';
  }

  @override
  String unitUpdatedAgo(int minutes) {
    return '$minutes 分鐘前更新';
  }

  @override
  String unitStale(int minutes) {
    return '已過期（$minutes 分鐘前更新）';
  }

  @override
  String get coordDegrees => '十進位度';

  @override
  String get coordDegreesMinutes => '度、分';

  @override
  String get coordDegreesMinutesSeconds => '度、分、秒';

  @override
  String get coordTwd97 => 'TWD97（二度分帶）';

  @override
  String get coordFormat => '座標格式';

  @override
  String get coordNotAvailable => '此位置不適用';

  @override
  String get crosshairCoordinates => '準星座標（點一列改為顯示格式）';

  @override
  String get gotoCoordinate => '前往座標';

  @override
  String get gotoCoordinateHint => '經緯度、MGRS、UTM 或 TWD97';

  @override
  String get gotoCoordinateInvalid => '無法辨識的座標';

  @override
  String get gotoAction => '前往';

  @override
  String get markHere => '在這裡放標記';

  @override
  String get copy => '複製';

  @override
  String get copied => '已複製';

  @override
  String get tracks => '移動軌跡';

  @override
  String get tracksShowOnMap => '在地圖顯示軌跡';

  @override
  String get tracksRetention => '軌跡保留時間';

  @override
  String get tracksRetentionHint => '自己的軌跡重開 App 仍保留；隊友的軌跡只在 App 執行期間';

  @override
  String get tracksEmpty => '還沒有軌跡。開啟定位時記錄自己的軌跡，連線時記錄隊友的軌跡。';

  @override
  String get trackMine => '我的軌跡';

  @override
  String trackSummary(String km, int points) {
    return '$km 公里・$points 點';
  }

  @override
  String get trackExport => '匯出 GPX';

  @override
  String get trackClear => '清除軌跡';

  @override
  String get trackExported => '已匯出軌跡';

  @override
  String get trackExportFailed => '無法匯出軌跡';

  @override
  String get measureFromHere => '從這裡量測距離方位';

  @override
  String measureInfo(String distance, String bearing, String eta) {
    return '$distance・$bearing・步行 $eta';
  }

  @override
  String get measurePin => '固定';

  @override
  String get measureRemove => '移除';

  @override
  String get houndStart => '追蹤';

  @override
  String get houndStop => '停止';

  @override
  String houndLost(String name) {
    return '$name：位置已消失';
  }

  @override
  String houndNoFix(String name) {
    return '$name：沒有自己的位置';
  }

  @override
  String houndArrived(String name) {
    return '已接近 $name';
  }

  @override
  String get geofence => '電子圍籬';

  @override
  String get geofences => '電子圍籬';

  @override
  String get geofenceHowTo =>
      '在地圖上長按即可在該處建立圓形圍籬，或用準星一點一點畫多邊形。自己（或隊友）進入、離開時會提醒。';

  @override
  String geofenceDefaultName(int n) {
    return '圍籬 $n';
  }

  @override
  String get fenceName => '名稱';

  @override
  String get fenceRadius => '半徑';

  @override
  String get fenceTrigger => '提醒時機';

  @override
  String get fenceTriggerEnter => '進入時';

  @override
  String get fenceTriggerExit => '離開時';

  @override
  String get fenceTriggerBoth => '進入或離開';

  @override
  String get fenceMonitor => '監看';

  @override
  String get fenceMonitorSelf => '只有自己';

  @override
  String get fenceMonitorEveryone => '自己與隊友';

  @override
  String get fenceNotifyTeam => '通知隊友';

  @override
  String get fenceNotifyTeamHint => '自己觸發時，隊友（NexTAK 與 ATAK）會收到圍籬警報';

  @override
  String fenceCircle(String radius) {
    return '圓形 $radius';
  }

  @override
  String fencePolygon(int n) {
    return '多邊形 $n 點';
  }

  @override
  String get fenceCircleHere => '在這裡建立圓形圍籬';

  @override
  String get fencePolygonHere => '從這裡畫多邊形圍籬';

  @override
  String fenceDraft(int n) {
    return '圍籬：$n 點。移動準星後加入頂點。';
  }

  @override
  String get fenceAddPoint => '加入頂點';

  @override
  String get fenceFinish => '完成';

  @override
  String get fenceYou => '你';

  @override
  String fenceEntered(String who, String fence) {
    return '$who 進入 $fence';
  }

  @override
  String fenceExited(String who, String fence) {
    return '$who 離開 $fence';
  }

  @override
  String get save => '儲存';

  @override
  String get edit => '編輯';

  @override
  String get dataPackage => '資料包';

  @override
  String get dataPackageHint =>
      '把標記與繪圖打包成 TAK 相容的 ZIP，交給 ATAK 或隊友；也可以匯入收到的資料包。';

  @override
  String get dataPackageImport => '匯入資料包';

  @override
  String get dataPackageName => '資料包名稱';

  @override
  String get dataPackageNoMarkers => '還沒有標記或繪圖。長按地圖可新增。';

  @override
  String get dataPackageExport => '匯出所選';

  @override
  String dataPackageExported(int count) {
    return '已匯出 $count 個項目';
  }

  @override
  String get dataPackageExportFailed => '無法建立資料包';

  @override
  String dataPackageNothing(int skipped) {
    return '資料包裡沒有可用的標記或繪圖（$skipped 項不支援）';
  }

  @override
  String dataPackageImportConfirm(int markers, int skipped) {
    return '要匯入 $markers 個項目嗎？$skipped 項不支援，會略過。';
  }

  @override
  String get importAction => '匯入';

  @override
  String dataPackageImported(int count) {
    return '已匯入 $count 個項目';
  }

  @override
  String get dataPackageImportFailed => '不是可讀取的資料包';

  @override
  String get photoMarker => '拍照標記';

  @override
  String get photoTake => '拍照';

  @override
  String get photoChoose => '從相簿選擇';

  @override
  String get photoFailed => '無法取得照片，請檢查相機與相片權限。';

  @override
  String get photoAtExif => '已放在照片的拍攝位置';

  @override
  String get photoAtMe => '照片沒有拍攝位置，已放在你目前的位置';

  @override
  String get photoAtCrosshair => '照片沒有拍攝位置，已放在地圖準星';

  @override
  String get markerPhotoAdd => '加入照片';

  @override
  String get markerPhotoReplace => '更換照片';

  @override
  String get markerPhotoRemove => '移除照片';

  @override
  String get markerPhotoRemoveConfirm => '要移除這個標記的照片嗎？標記會保留。';

  @override
  String get casualty => '傷患回報';

  @override
  String get casualtyMine => '我的傷患';

  @override
  String get casualtyReceived => '收到的';

  @override
  String get casualtyNew => '新增傷患';

  @override
  String get casualtyAddHere => '在此新增傷患';

  @override
  String get casualtyEmpty => '沒有傷患。按 + 新增，只有後送等級與搬運方式必填。';

  @override
  String get casualtyReceivedEmpty =>
      '還沒收到傷患回報。TAK 聊天或 Mesh 收到的 MIST、9-Line 會顯示在這裡。';

  @override
  String casualtyNumber(int n) {
    return '傷患 $n';
  }

  @override
  String get casualtyNotSent => '未送出';

  @override
  String casualtySentAt(String time) {
    return '已送出 $time';
  }

  @override
  String get casualtySend => '送出';

  @override
  String get casualtySent => '已經 TAK 聊天與 Mesh（已連線的）送出';

  @override
  String get casualtyNoLink => '沒有連上 TAK Server 或 Mesh 電台，已存在手機上。';

  @override
  String get casualtyIncomplete => '請先選後送等級與搬運方式。';

  @override
  String get casualtyTooLong => '內容太長，Mesh 放不下。請減少傷勢或處置項目。';

  @override
  String get casualtyDeleteConfirm => '要刪除這位傷患嗎？不會通知其他人。';

  @override
  String get casualtyPrecedenceTitle => '後送等級';

  @override
  String get casualtyTransportTitle => '搬運方式';

  @override
  String get casualtyMechanismTitle => 'M 受傷機轉';

  @override
  String get casualtyInjuriesTitle => 'I 傷勢';

  @override
  String get casualtySignsTitle => 'S 生命徵象';

  @override
  String get casualtyTreatmentTitle => 'T 處置';

  @override
  String get casualtyRemarks => '備註';

  @override
  String get casualtyAddInjury => '新增傷勢';

  @override
  String get casualtyEditInjury => '傷勢';

  @override
  String get casualtySide => '左右';

  @override
  String get casualtyLeft => '左';

  @override
  String get casualtyRight => '右';

  @override
  String get casualtyRegionTitle => '部位';

  @override
  String get casualtyInjuryKindTitle => '傷情';

  @override
  String get casualtyOther => '其他';

  @override
  String get casualtyOtherHint => '英文短文字';

  @override
  String get casualtyAvpuTitle => '意識（AVPU）';

  @override
  String get casualtyBreathingTitle => '呼吸';

  @override
  String get casualtyRadialTitle => '橈動脈';

  @override
  String get casualtyRadialYes => '摸得到';

  @override
  String get casualtyRadialNo => '摸不到';

  @override
  String get casualtyRr => '呼吸次數／分';

  @override
  String get casualtyHr => '脈搏／分';

  @override
  String get casualtyTqSite => '止血帶位置';

  @override
  String casualtyTqTime(String time) {
    return '上止血帶 $time';
  }

  @override
  String get casualtyNone => '無';

  @override
  String casualtyFrom(String callsign) {
    return '來自 $callsign';
  }

  @override
  String get casualtyRaw => '原文';

  @override
  String casualtyMist(int seq, int total) {
    return 'MIST $seq/$total';
  }

  @override
  String get nineLine => '9-Line 後送請求';

  @override
  String get nineLineSendFirst => '先送 1–5 行';

  @override
  String get nineLineCancel => '撤回請求';

  @override
  String get nineLineCancelConfirm => '要送出撤回這份 9-Line 嗎？';

  @override
  String get nineLineCancelled => '已送出撤回';

  @override
  String nineLineCreated(String time) {
    return '請求時間 $time';
  }

  @override
  String nineLineLine(int n) {
    return '第 $n 行';
  }

  @override
  String get nineLine1 => '接運點位置（MGRS）';

  @override
  String get nineLine1Here => '用我的位置';

  @override
  String get nineLine2Freq => '頻率';

  @override
  String get nineLine2Call => '呼號';

  @override
  String get nineLine3 => '各等級人數';

  @override
  String get nineLine4 => '特殊裝備';

  @override
  String get nineLine5 => '擔架／行走';

  @override
  String get nineLine6War => '接運點安全';

  @override
  String get nineLine6Peace => '傷型';

  @override
  String get nineLine7 => '接運點標示';

  @override
  String get nineLine8 => '傷患身分類別';

  @override
  String get nineLine9War => '核生化汙染';

  @override
  String get nineLine9Peace => '地形與障礙';

  @override
  String get nineLineCounted => '依傷患清單計算';

  @override
  String get casualtySettings => '傷患回報設定';

  @override
  String get casualtyZulu => '傳出時間用 Zulu（UTC）';

  @override
  String get casualtyZuluHint => '關閉時用本機時區字母（例如 UTC+8 為 H）；非整點時區一律用 Z。';

  @override
  String get casualtyPeacetime => '平時版 9-Line';

  @override
  String get casualtyPeacetimeHint => '第 6、9 行改為傷型與地形文字，不是接運點安全與核生化。';

  @override
  String get casualtyDefaultFreq => '預設頻率（第 2 行）';

  @override
  String get casualtyDefaultCall => '預設呼號（第 2 行）';

  @override
  String casualtyPrecedence(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'urgent': '緊急',
      'urgentSurgical': '緊急手術',
      'priority': '優先',
      'routine': '例行',
      'convenience': '方便',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyTransport(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'litter': '擔架',
      'ambulatory': '可行走',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyMechanism(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'GSW': '槍傷',
      'BLAST': '爆炸',
      'FRAG': '破片',
      'MVC': '車禍',
      'FALL': '墜落',
      'BURN': '燒燙',
      'BLUNT': '鈍挫',
      'STAB': '刺傷',
      'CRUSH': '擠壓',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyRegion(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'HEAD': '頭',
      'FACE': '臉',
      'NECK': '頸',
      'CHEST': '胸',
      'ABD': '腹',
      'PELV': '骨盆',
      'UARM': '上臂',
      'FARM': '前臂',
      'HAND': '手',
      'THIGH': '大腿',
      'LEG': '小腿',
      'FOOT': '足',
      'UBACK': '上背',
      'LBACK': '下背',
      'BUTT': '臀',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyInjury(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'BLEED': '出血',
      'GSW': '槍傷',
      'AMP': '截肢',
      'FX': '骨折',
      'BURN': '燒燙',
      'LAC': '撕裂',
      'PEN': '穿刺',
      'CONT': '挫傷',
      'PAIN': '疼痛',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyTreatment(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'TQ': '止血帶',
      'PD': '加壓包紮',
      'HEMO': '止血敷料',
      'NPA': '鼻咽呼吸道',
      'CS': '胸封',
      'NDC': '針刺減壓',
      'IVIO': '靜脈／骨內',
      'TXA': 'TXA',
      'PAINMED': '止痛',
      'ABX': '抗生素',
      'HYPO': '保暖',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyAvpu(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'alert': '清醒',
      'voice': '對聲音有反應',
      'pain': '對痛有反應',
      'unresponsive': '無反應',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyBreathing(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'normal': '正常',
      'labored': '困難',
      'absent': '無',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineEquipment(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': '無',
      'B': '吊掛',
      'C': '破拆',
      'D': '呼吸器',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineSecurity(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'N': '無敵情',
      'P': '可能有敵',
      'E': '有敵，需謹慎',
      'X': '需武裝護送',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineMarking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': '布板',
      'B': '煙火信號',
      'C': '煙',
      'D': '無',
      'E': '其他',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineNationality(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': '我方軍人',
      'B': '我方平民',
      'C': '他方軍人',
      'D': '他方平民',
      'E': '戰俘或被拘留者',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineCbrn(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'N': '核',
      'B': '生',
      'C': '化',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get shapes => '繪圖';

  @override
  String get shapeDrawHere => '從這裡畫圖';

  @override
  String get shapeLine => '線';

  @override
  String get shapePolygon => '多邊形';

  @override
  String get shapeRectangle => '矩形';

  @override
  String get shapeCircle => '圓形';

  @override
  String get shapeName => '名稱';

  @override
  String get shapeColor => '顏色';

  @override
  String get shapeFill => '半透明填色';

  @override
  String shapeRadius(int m) {
    return '半徑 $m 公尺';
  }

  @override
  String shapePoints(int n) {
    return '$n 點';
  }

  @override
  String get shapeMine => '我畫的';

  @override
  String get shapeTeammate => '隊友';

  @override
  String get shapeFromTeam => '隊友畫的';

  @override
  String get shapeShowReceived => '顯示隊友的圖形';

  @override
  String get shapesEmpty => '還沒有圖形。長按地圖，選「從這裡畫圖」。';

  @override
  String get shapeHideLocal => '從我的地圖移除';

  @override
  String shapeDraftPoints(String kind, int n) {
    return '$kind：$n 點。移動準星後加入頂點。';
  }

  @override
  String shapeDraftSize(String kind) {
    return '$kind：把準星移到對角或邊緣後按完成。';
  }

  @override
  String get shapeAddPoint => '加入頂點';

  @override
  String get shapeFinish => '完成';

  @override
  String get shapeNew => '新增圖形';

  @override
  String shapeDefaultName(String kind, int n) {
    return '$kind $n';
  }

  @override
  String get shapeInvalid => '點數不足，無法建立這種圖形';

  @override
  String get rangeRings => '範圍環';

  @override
  String get rangeRingsHere => '從這裡畫範圍環';

  @override
  String rangeRingCount(int n) {
    return '$n 圈';
  }

  @override
  String get rangeRingSpacing => '每圈間隔';

  @override
  String get rangeRingBearingLines => '每 45° 方位線（靶心）';

  @override
  String get rangeRingFollowSelf => '以我為中心（跟著我移動）';

  @override
  String rangeRingInfo(String spacing, int n, String outer) {
    return '範圍環：每圈 $spacing × $n 圈（最外圈 $outer）';
  }

  @override
  String get rangeRingRemove => '移除';

  @override
  String get rangeRingsClear => '移除所有範圍環';

  @override
  String get alertChannelEmergency => '緊急警報';

  @override
  String get alertChannelGeofence => '電子圍籬警報';

  @override
  String get alertChannelChat => '聊天訊息';

  @override
  String alertEmergencyBody(String callsign) {
    return '$callsign 需要協助，打開 NexTAK 查看位置。';
  }

  @override
  String alertChatRoomTitle(String callsign) {
    return '$callsign（所有聊天室）';
  }

  @override
  String alertChatMore(String title, int count) {
    return '$title（$count 則）';
  }

  @override
  String alertGeofenceBody(String callsign) {
    return '$callsign 進出電子圍籬，打開 NexTAK 查看位置。';
  }

  @override
  String get routePlans => '路線';

  @override
  String get routePlansEmpty => '還沒有路線。長按地圖選「從這裡規劃路線」，或匯入含路線的資料包。';

  @override
  String get routePlanHere => '從這裡規劃路線';

  @override
  String get routePlanName => '路線名稱';

  @override
  String get routePlanNew => '新路線';

  @override
  String routePlanDefaultName(int count) {
    return '路線 $count';
  }

  @override
  String get routePlanShare => '分享給隊友';

  @override
  String get routePlanShareOffline => '請先連上 TAK Server 或電台';

  @override
  String get routePlanNavigate => '導航到終點';

  @override
  String get routePlanShowOnMap => '在地圖上顯示';

  @override
  String routePlanPoints(int count) {
    return '$count 個點';
  }

  @override
  String get routePlanShared => '已分享';

  @override
  String routePlanDraft(int count) {
    return '路線：$count 個點';
  }

  @override
  String routePlanSharedToast(int count) {
    return '已經由 $count 個連線分享路線';
  }

  @override
  String get routePlanSaved => '已儲存路線';

  @override
  String get nightMode => '夜間紅光模式';

  @override
  String get nightModeHint => '整個畫面改成暗紅色，夜間不刺眼、比較不容易暴露位置';

  @override
  String get rollCall => '點名';

  @override
  String get rollCallHint => '在「所有聊天室」請大家回報狀態。隊友一鍵回覆；ATAK 使用者也看得到訊息，可以直接回「OK」。';

  @override
  String get rollCallStart => '發起點名';

  @override
  String get rollCallOffline => '請先連上 TAK Server 或電台';

  @override
  String get rollCallNone => '目前沒有點名。';

  @override
  String rollCallBy(String who, String time) {
    return '$who 於 $time 發起點名';
  }

  @override
  String rollCallAnswered(int answered, int total) {
    return '已回覆 $answered／$total 人';
  }

  @override
  String get rollCallOk => 'OK';

  @override
  String get rollCallNeedSupport => '需要支援';

  @override
  String get rollCallHurt => '受傷';

  @override
  String get rollCallNoReply => '未回覆';

  @override
  String rollCallIncoming(String who) {
    return '$who 發起點名';
  }

  @override
  String get rollCallReplyOk => '回覆 OK';

  @override
  String get aar => '行動後檢討';

  @override
  String get aarHint => '任務期間記錄位置、所有聊天室訊息與緊急警報，之後在地圖上依時間重播。記錄只存在這支手機。';

  @override
  String get aarStart => '開始記錄';

  @override
  String aarStop(String elapsed) {
    return '停止記錄（$elapsed）';
  }

  @override
  String get aarName => '記錄名稱';

  @override
  String aarDefaultName(String date) {
    return '任務 $date';
  }

  @override
  String get aarEmpty => '還沒有記錄。';

  @override
  String get aarLoadFailed => '無法開啟這份記錄';

  @override
  String get aarNoEvents => '這個時間點之前還沒有聊天或警報。';

  @override
  String aarAlert(String callsign, String kind) {
    return '$callsign：$kind';
  }

  @override
  String aarAlertCancelled(String callsign) {
    return '$callsign 取消警報';
  }

  @override
  String get routePlanFollow => '跟隨並回報檢查點';

  @override
  String get routePlanFollowHint => '每個點都是檢查點，到達時自動在所有聊天室回報';

  @override
  String get routePlanFollowStop => '停止跟隨';

  @override
  String routePlanCheckpointReached(int index, String name, String reported) {
    return '已到達「$name」第 $index 檢查點$reported';
  }

  @override
  String routePlanEndReached(String name, String reported) {
    return '已到達「$name」終點$reported';
  }

  @override
  String get routePlanReported => '，已回報隊友';

  @override
  String get chatReceiptDelivered => '已送達';

  @override
  String get chatReceiptRead => '已讀';

  @override
  String get losHere => '通視分析：從我到這裡';

  @override
  String get losTitle => '通視分析';

  @override
  String get losObserverHeight => '我的離地高度（公尺）';

  @override
  String get losTargetHeight => '目標離地高度（公尺）';

  @override
  String get losRecalculate => '重新計算';

  @override
  String get losCalculating => '計算中…';

  @override
  String losDownloading(int done, int total) {
    return '下載高程資料 $done / $total';
  }

  @override
  String get losVisible => '看得到：視線沒有被地形遮蔽。';

  @override
  String losBlocked(String distance) {
    return '被地形遮蔽，遮蔽點離你 $distance。';
  }

  @override
  String losSummary(String distance, int observer, int target, int clearance) {
    return '距離 $distance。地面高程：你 $observer 公尺、目標 $target 公尺。視線最低餘裕 $clearance 公尺。';
  }

  @override
  String get losNote => '高程約 30 公尺解析度，部分含樹木與建物，結果僅供參考。下載過的區域可離線分析。';

  @override
  String get losErrorDownload => '無法下載高程資料。請先在有網路時分析一次這個區域。';

  @override
  String get losErrorTooFar => '距離太遠，通視分析最遠 50 公里。';

  @override
  String get losErrorMissing => '這個區域沒有高程資料。';

  @override
  String losErrorUnknown(String code) {
    return '通視分析失敗（$code）。';
  }

  @override
  String get losNeedFix => '正在等待你的定位。';

  @override
  String get losDownloadTitle => '下載高程資料？';

  @override
  String losDownloadBody(int count) {
    return '需要從 Terrain Tiles on AWS（Amazon S3）下載 $count 張高程圖磚，伺服器會因此知道你與目標附近的區域。下載後這個區域可離線分析。';
  }

  @override
  String get losDownloadOk => '下載';

  @override
  String get losErrorTooManyTiles => '一次需要的高程資料太多，請選近一點的點。';

  @override
  String get losCancelled => '未下載。要分析時再按重新計算。';

  @override
  String get viewshedHere => '可視範圍：從這裡';

  @override
  String get viewshedTitle => '可視範圍';

  @override
  String get viewshedRadius => '半徑';

  @override
  String get viewshedObserverHeight => '觀測點離地高度（公尺）';

  @override
  String get viewshedRun => '顯示';

  @override
  String get viewshedCalculating => '計算可視範圍中…';

  @override
  String viewshedResult(String radius, int percent) {
    return '可視範圍 $radius：$percent% 看得到（綠色看得到、紅色看不到）。';
  }

  @override
  String get viewshedClear => '清除';

  @override
  String get viewshedErrorTooLarge => '半徑太大，可視範圍最大 10 公里。';

  @override
  String get viewshedErrorArea => '太靠近地圖邊緣或 180° 經線，無法計算可視範圍。';

  @override
  String get exposureHere => '從這裡檢查路線暴露';

  @override
  String get exposurePickRoute => '要從這個觀察點檢查哪一條路線？';

  @override
  String get exposureCalculating => '檢查路線暴露中…';

  @override
  String exposureResult(String route, String length, int percent) {
    return '$route：有 $length（$percent%）會被這個點看到（紅色）。';
  }

  @override
  String exposureNone(String route) {
    return '$route：整條路線都不會被這個點看到。';
  }

  @override
  String get exposureOutOfRange => '超過 50 公里的路段未檢查。';

  @override
  String get exportMapFile => '匯出地圖檔';

  @override
  String get exportMapDone => '地圖檔已儲存';

  @override
  String get exportMapFailed => '無法儲存地圖檔';

  @override
  String get exportMapMissing => '找不到地圖檔';

  @override
  String get exportMapUnsupported => '這台裝置不支援儲存大型檔案';

  @override
  String losSummaryPoints(
    String distance,
    int observer,
    int target,
    int clearance,
  ) {
    return '距離 $distance。地面高程：起點 $observer 公尺、終點 $target 公尺。視線最低餘裕 $clearance 公尺。';
  }

  @override
  String losHeightDiff(String diff, String distance) {
    return '高差：終點比起點 $diff 公尺（水平距離 $distance）。';
  }

  @override
  String get elevationHere => '這裡的海拔';

  @override
  String elevationResult(int m) {
    return '海拔約 $m 公尺';
  }

  @override
  String elevationFromYou(String diff) {
    return '與你所在處的高差 $diff 公尺';
  }

  @override
  String get elevationNoData => '這個點沒有高程資料';

  @override
  String get elevationLooking => '查詢海拔中…';

  @override
  String get measureProfile => '高程剖面與高差';

  @override
  String losBlockedPoints(String distance) {
    return '被地形遮蔽，遮蔽點離起點 $distance。';
  }

  @override
  String get hlzHere => '直升機降落區檢查';

  @override
  String get hlzTitle => '直升機降落區';

  @override
  String get hlzDiameter => '降落區直徑';

  @override
  String get hlzCalculating => '計算坡度中…';

  @override
  String get hlzSuitable => '適合：坡度 7° 以內';

  @override
  String get hlzCaution => '注意：坡度 7–15°，降落可能困難';

  @override
  String get hlzUnsuitable => '不適合：坡度超過 15°';

  @override
  String hlzSummary(String max, String mean, int relief, int elevation) {
    return '最大坡度 $max°，平均 $mean°。高低落差 $relief 公尺。海拔 $elevation 公尺。';
  }

  @override
  String hlzNote(int spacing) {
    return '高程資料約 $spacing 公尺解析度，看不到樹木、電線、石塊與建物；降落前須實地確認。';
  }

  @override
  String get hlzMark => '標記為降落區';

  @override
  String get creditsTitle => '開源與資料來源';

  @override
  String get creditsSubtitle => '地圖、道路、高程資料來源與授權';

  @override
  String get creditsIntro => 'NexTAK 是開源軟體，使用下列資料來源。地圖上的小 ⓘ 會顯示目前地圖的來源。';

  @override
  String get creditUsageOsm => '地圖資料、道路與地名';

  @override
  String get creditUsageBasemap => '內建地圖與離線地圖下載';

  @override
  String get creditUsageRouting => '沒有離線道路資料時的線上路線';

  @override
  String get creditUsageRoadData => '離線道路資料下載';

  @override
  String get creditUsageTerrain => '通視、可視範圍、路線暴露、海拔與降落區檢查的高程';

  @override
  String get creditsImported => '你匯入的圖源';

  @override
  String get creditsLicensesHint => 'App 內開源軟體的授權條款';

  @override
  String get navPointer => '方向箭頭';

  @override
  String get navPointerNext => '下一個轉彎';

  @override
  String get navPointerNorthUp => '北方朝上（無指南針）';

  @override
  String navPointerLabel(int deg) {
    return '箭頭指向 $deg 度';
  }

  @override
  String get toolbarEdit => '自訂工具列';

  @override
  String get toolbarReset => '還原預設';

  @override
  String toolbarPinned(int n, int max) {
    return '常駐在工具列（$n/$max）';
  }

  @override
  String get toolbarPinnedHint => '一直顯示在畫面上，拖曳調整順序。';

  @override
  String get toolbarInMore => '收在「更多」裡';

  @override
  String get toolbarFull => '工具列已滿，先移除一個。';

  @override
  String get toolbarPin => '加到工具列';

  @override
  String get toolbarUnpin => '移到「更多」';

  @override
  String get panelOpacity => '面板透明度';

  @override
  String get panelClose => '關閉';

  @override
  String get panelExpand => '全螢幕開啟';

  @override
  String get mapBtnLayers => '圖層';

  @override
  String get mapBtnLocate => '定位';

  @override
  String get linkShortOn => '在線';

  @override
  String get linkShortOff => '離線';

  @override
  String get linkShortWait => '連線中';

  @override
  String get linkShortSetup => '需設定';

  @override
  String get toolGroupComms => '通訊';

  @override
  String get toolGroupMap => '地圖與標記';

  @override
  String get toolGroupOps => '任務與演練';

  @override
  String get toolGroupSystem => '系統';

  @override
  String get mapBtnFollow => '跟隨';

  @override
  String get mapBtnHeading => '朝向';

  @override
  String get mapBtnNorth => '北';

  @override
  String get followTip => '地圖跟著我的位置（再按一下改成依手機朝向旋轉）';

  @override
  String get headingTip => '地圖依手機朝向旋轉（再按一下回到北朝上）';

  @override
  String get northUpTip => '把地圖轉回北朝上';

  @override
  String get headingUnavailable => '這支手機沒有方向感測器，地圖維持北朝上並跟著你的位置。';

  @override
  String get search => '搜尋';

  @override
  String get searchHint => '名稱、呼號或座標';

  @override
  String get searchClear => '清除';

  @override
  String get searchEmpty => '找不到符合的項目';

  @override
  String get searchNothing => '地圖上還沒有東西。可以直接輸入座標跳過去。';

  @override
  String get searchKindCoordinate => '座標';

  @override
  String get searchKindContact => '隊友';

  @override
  String get searchKindMarker => '標記';

  @override
  String get searchKindShape => '圖形';

  @override
  String get searchKindRoute => '路線';

  @override
  String get searchKindFence => '電子圍籬';

  @override
  String get roster => '隊友名單';

  @override
  String get rosterEmpty => '還沒有隊友。連上 TAK Server 或 Mesh 電台後就會出現。';

  @override
  String get unitDirectMessage => '私訊';

  @override
  String get unitNavigateTo => '導航過去';

  @override
  String rosterCount(int n) {
    return '$n 位隊友';
  }

  @override
  String get radialMarker => '標記';

  @override
  String get radialShape => '繪圖';

  @override
  String get radialRings => '範圍環';

  @override
  String get radialMeasure => '量測';

  @override
  String get radialLos => '通視';

  @override
  String get radialWalk => '步行前往';

  @override
  String get lpGroupMark => '標記與繪圖';

  @override
  String get lpGroupMeasure => '量測與地形';

  @override
  String get lpGroupNav => '導航';

  @override
  String get mapLayers => '地圖上顯示';

  @override
  String get layerTeammates => '隊友';

  @override
  String get layerMarkers => '標記';

  @override
  String get layerDrawings => '圖形與圍籬';

  @override
  String get layerRoutes => '路線與軌跡';

  @override
  String get areaSelectHint => '拖曳、縮放地圖並拉動四角，框出要下載的範圍';

  @override
  String get areaSelectNext => '下一步';

  @override
  String get backtrack => '沿軌跡返回';

  @override
  String backtrackName(String time) {
    return '返回 $time';
  }

  @override
  String routeGuideCaption(int n, int total, String name) {
    return '檢查點 $n/$total · $name';
  }

  @override
  String get zoomIn => '放大';

  @override
  String get zoomOut => '縮小';

  @override
  String get noGpsFix => '無 GPS 定位';

  @override
  String get noGpsFixTip => '尚未取得位置，點此定位';

  @override
  String speedKmh(String v) {
    return '$v km/h';
  }

  @override
  String altitudeM(String v) {
    return '$v m';
  }

  @override
  String accuracyM(String v) {
    return '±$v m';
  }

  @override
  String headingTrue(String v) {
    return '$v°T';
  }

  @override
  String get toolbarAtBottom => '直式時工具列放在下方';

  @override
  String get toolbarAtBottomHint => '關閉：與 ATAK 相同在右上；開啟：放在底部，單手好按。';

  @override
  String get quickStatus => '狀態回報';

  @override
  String get quickStatusHint => '按一下就以英文縮寫送到所有聊天室；ATAK 使用者也看得到，也能手打同樣的字回報。';

  @override
  String get qsOk => '正常';

  @override
  String get qsMoving => '移動中';

  @override
  String get qsHolding => '原地待命';

  @override
  String get qsNeedSupport => '需要支援';

  @override
  String get qsContact => '接敵';

  @override
  String get qsRtb => '返回基地';

  @override
  String quickStatusSent(String status) {
    return '已送出：$status';
  }

  @override
  String get room => '房間';

  @override
  String get roomJoinHint => '掃描主辦方或隊友給你的 QR Code 就能加入，不需要帳號。';

  @override
  String get roomCallsign => '呼號';

  @override
  String get roomCallsignHint => '同隊與主辦方看得到';

  @override
  String get roomScan => '掃描入場碼';

  @override
  String get roomEntering => '入場中…';

  @override
  String get roomLeave => '離開房間';

  @override
  String get roomLeaveConfirm => '離開後要再入場，需要新的入場碼。';

  @override
  String get roomStandby => '待命';

  @override
  String get roomActive => '進行中';

  @override
  String get roomNoSide => '等待分隊';

  @override
  String get roomOrganizer => '主辦方';

  @override
  String get roomSide => '隊伍';

  @override
  String get roomState => '狀態';

  @override
  String get roomVenue => '場地';

  @override
  String get roomConnection => '連線';

  @override
  String get roomPrivacy => '場地開的房間：主辦方看得到各隊的位置與所有訊息，包含私訊。';

  @override
  String get roomSideCleared => '換隊時，先前隊伍的位置與訊息會清除。';

  @override
  String get roomLastServer => '進入房間會中斷 TAK Server 連線。';

  @override
  String get errTakInRoom => '請先離開房間，再連線 TAK Server';

  @override
  String get errRoomNotACode => '這不是入場碼';

  @override
  String get errRoomCodeInvalid => '這張入場碼已失效，請主辦方重新發一張。';

  @override
  String get errRoomCodeUsed => '這張入場碼已被另一支手機使用';

  @override
  String get errRoomEnded => '這個場次已結束';

  @override
  String get errRoomFull => '房間已滿';

  @override
  String get errRoomRemoved => '主辦方已將你移出房間';

  @override
  String get errRoomReplaced => '你的入場資格已轉到另一支手機';

  @override
  String get errRoomUnauthorized => '入場資格已失效';

  @override
  String get errRoomServer => '房間服務沒有回應，請再試一次。';

  @override
  String get lobby => '大廳';

  @override
  String get lobbyServer => '大廳位址';

  @override
  String get lobbyLogin => '帳號';

  @override
  String get lobbyLoginHint => '3 到 32 個英數字或 . _ -';

  @override
  String get lobbyPassword => '密碼';

  @override
  String get lobbyPasswordHint => '至少 10 個字元';

  @override
  String get lobbySignIn => '登入';

  @override
  String get lobbyRegister => '建立帳號';

  @override
  String get lobbyHaveAccount => '我已經有帳號';

  @override
  String get lobbySignOut => '登出';

  @override
  String get lobbyDeleteAccount => '刪除帳號';

  @override
  String get lobbyDeleteAccountConfirm => '刪除後無法復原。之後仍可用入場碼進入房間。';

  @override
  String get lobbyIntro => '登入後可以看各場地的房間與人數。用入場碼進房間不需要帳號。';

  @override
  String get lobbyRefresh => '重新整理';

  @override
  String get lobbyEmpty => '目前沒有場地';

  @override
  String get lobbyNoRooms => '目前沒有開放的房間';

  @override
  String get lobbyList => '清單';

  @override
  String get lobbyMap => '地圖';

  @override
  String get lobbyScanHint => '入場碼請向場地櫃台索取';

  @override
  String get lobbyMyVenues => '我管理的場地';

  @override
  String get lobbyAddVenue => '登錄場地';

  @override
  String get venueFee => '費用';

  @override
  String get venueRules => '規則';

  @override
  String get venueIntro => '介紹';

  @override
  String get venueRooms => '房間';

  @override
  String get venueNavigate => '導航';

  @override
  String get venueName => '場地名稱';

  @override
  String get venueArea => '地區';

  @override
  String get venuePosition => '位置（緯度, 經度）';

  @override
  String get venuePositionInvalid => '請輸入緯度與經度，例如 25.03, 121.56';

  @override
  String get venueReverify => '更改名稱或位置後需要重新驗證。';

  @override
  String get venuePending => '等待驗證。通過後才能開房間。';

  @override
  String get venueStaff => '工作人員';

  @override
  String get venueStaffAdd => '新增工作人員';

  @override
  String get venueStaffHint => '工作人員可以發碼、管理房間與玩家。';

  @override
  String get venueOwner => '業者';

  @override
  String get venueRemove => '移除';

  @override
  String get venueTabCodes => '發碼';

  @override
  String get venueTabRooms => '房間';

  @override
  String get venueTabPlayers => '玩家';

  @override
  String get venueTabReport => '報表';

  @override
  String get venueNoSession => '請先開房間';

  @override
  String get codeStart => '開始發碼';

  @override
  String get codeStop => '停止發碼';

  @override
  String get codeHint => '一人一張。這張用掉後會自動換下一張。';

  @override
  String get codeReplace => '作廢並換一張';

  @override
  String get codeEntered => '已入場';

  @override
  String get codeReissue => '換手機重新發碼';

  @override
  String get codeReissueHint => '新手機入場後，舊手機會中斷。人數不變。';

  @override
  String get sessionNew => '開房間';

  @override
  String get sessionName => '房間名稱';

  @override
  String get sessionCapacity => '人數上限';

  @override
  String get sessionSides => '隊伍，以逗號分隔';

  @override
  String get sessionSidesDefault => '紅隊, 藍隊';

  @override
  String get sessionStart => '開始';

  @override
  String get sessionPause => '回到待命';

  @override
  String get sessionEnd => '結束房間';

  @override
  String get sessionEndConfirm => '所有人會中斷連線，未使用的入場碼失效，而且無法復原。';

  @override
  String get sessionOrganize => '以主辦方進入';

  @override
  String get sessionInRoom => '請先離開目前的房間';

  @override
  String get sessionEnded => '已結束';

  @override
  String get playerSplit => '建議分隊';

  @override
  String get playerSplitTitle => '建議分隊';

  @override
  String get playerSplitHint => '點玩家可以換隊。按下套用才會生效。';

  @override
  String get playerSplitNone => '所有人都已分隊';

  @override
  String get playerApply => '套用';

  @override
  String get playerRemove => '移出房間';

  @override
  String get playerRemoveConfirm => '玩家會中斷連線，要再入場需要新的入場碼。';

  @override
  String playerMove(String side) {
    return '換到 $side';
  }

  @override
  String get playerOffline => '離線';

  @override
  String get playerNone => '還沒有玩家';

  @override
  String get reportIssued => '發出';

  @override
  String get reportVoided => '作廢';

  @override
  String get reportWaiting => '未使用';

  @override
  String get reportHint => '發出 = 已入場 + 作廢 + 未使用';

  @override
  String get errLobbyServer => '請輸入有效的 https 位址';

  @override
  String get errLoginFailed => '帳號或密碼錯誤';

  @override
  String get errLoginTaken => '這個帳號已有人使用';

  @override
  String get errTooManyAttempts => '嘗試次數過多，請 15 分鐘後再試';

  @override
  String get errSignInAgain => '請重新登入';

  @override
  String get errVenueForbidden => '你沒有這項權限';

  @override
  String get errVenueInput => '請檢查填寫的內容';

  @override
  String get errVenueNotFound => '找不到';

  @override
  String get errVenueNotVerified => '場地尚未通過驗證';

  @override
  String get errTooManyRooms => '已達場地可同時開放的房間上限';

  @override
  String get errLastOwner => '場地至少要有一位業者';

  @override
  String get demoSession => '示範場';

  @override
  String get demoStart => '先試試示範場';

  @override
  String get demoHint => '這裡的隊友是模擬的，所有內容都不會離開這支手機。';

  @override
  String get demoLeaveConfirm => '示範場會關閉。';

  @override
  String get demoHello => '歡迎。長按訊息可以回覆或加上表情。';

  @override
  String get demoMarker => '集合點';

  @override
  String get demoMarkerPlaced => '我放了一個集合點，點提示可以在地圖上看到。';

  @override
  String get demoReply => '收到';

  @override
  String get errRoomKey => '加密金鑰不符，請向開場者索取新的連結';

  @override
  String get errSessionsOff => '這台伺服器沒有開放玩家自行開場';

  @override
  String get errServerBusy => '伺服器目前額滿，請稍後再試';

  @override
  String get errRateLimited => '操作太頻繁，請稍後再試';

  @override
  String get errTooLarge => '檔案太大，或場次的空間已用完';

  @override
  String get errNotAllowed => '只有開場者可以這樣做';

  @override
  String get errBadRequest => '請檢查輸入的內容後再試';

  @override
  String get errMemberGone => '這位成員已經離開';

  @override
  String get errRequestDenied => '開場者沒有同意，或申請已過期';

  @override
  String get errDemoMesh => '進入示範場前請先中斷 Mesh 電台';

  @override
  String get playJoin => '加入';

  @override
  String playJoinFrom(String server) {
    return '你受邀加入 $server 上的場次';
  }

  @override
  String get playPaste => '貼上邀請連結';

  @override
  String get playNew => '自己開場';

  @override
  String get playName => '場次名稱';

  @override
  String get playServer => '伺服器位址';

  @override
  String get playOpen => '開場';

  @override
  String get playOpening => '正在開場…';

  @override
  String get playPrivacy => '位置、訊息、照片與語音都在手機上加密，伺服器看不到內容。拿到邀請連結的人都能加入。';

  @override
  String get playLeaveConfirm => '這個場次的訊息與照片會從這支手機刪除，要回來需要邀請連結。';

  @override
  String get playAlreadyInside => '請先離開目前的房間，再重新開啟邀請連結。';

  @override
  String get playWaiting => '正在等開場者同意…';

  @override
  String get playStart => '開始';

  @override
  String get playPause => '暫停';

  @override
  String get playStandbyHint => '開始之前不會分享位置，現在可以先聊天。';

  @override
  String get playActiveHint => '所有人正在分享位置。';

  @override
  String get playInvite => '邀請';

  @override
  String get playInviteHint => '隊友掃描或點開連結就能加入，不需要帳號。';

  @override
  String get playShare => '分享';

  @override
  String playShareText(String link) {
    return '加入我的 NexTAK 場次：$link';
  }

  @override
  String get playCopy => '複製連結';

  @override
  String get playLinkCopied => '已複製連結';

  @override
  String get playNewLink => '換新邀請連結';

  @override
  String get playNewLinkConfirm => '舊的連結與 QR Code 會失效，已加入的人不受影響。';

  @override
  String get playPublic => '公開在大廳';

  @override
  String get playPublicHint => '登入大廳的玩家看得到名稱與人數，每個申請都要你同意。';

  @override
  String get playPublicSignIn => '請先登入同一台伺服器的大廳。';

  @override
  String get playPublicConfirm => '這個名稱會顯示給大廳裡的所有人，不會加密。';

  @override
  String get playPublicTitle => '公開名稱';

  @override
  String get playPublish => '公開';

  @override
  String get playHostOnly => '只有開場者能發言';

  @override
  String get playHostOnlyHint => '適用於所有聊天室，群組與私訊不受影響。';

  @override
  String get playEnd => '結束場次';

  @override
  String get playEndConfirm => '所有人會中斷連線，而且不能再重新開啟。';

  @override
  String playRequest(String name) {
    return '$name 想加入';
  }

  @override
  String get playAccept => '同意';

  @override
  String get playDeny => '拒絕';

  @override
  String playMembers(int count) {
    return '成員（$count）';
  }

  @override
  String get playYou => '你';

  @override
  String get playHost => '開場者';

  @override
  String get playOnline => '在線';

  @override
  String get playOffline => '離線';

  @override
  String get playKick => '移除';

  @override
  String playKickConfirm(String name) {
    return '$name 會被移除，該手機不能再加入，邀請連結也會換新。';
  }

  @override
  String get playHandOver => '交接為開場者';

  @override
  String playHandOverConfirm(String name) {
    return '$name 會成為開場者，你會變成一般成員。';
  }

  @override
  String get readyOk => '手機已準備好';

  @override
  String get readyTitle => '開始前請先處理';

  @override
  String get readyLocation => '尚未允許定位';

  @override
  String get readyPrecise => '只允許了大概位置';

  @override
  String get readyGps => '手機的定位功能已關閉';

  @override
  String get readyNotifications => '通知已關閉';

  @override
  String get readyBattery => '電池最佳化可能讓背景分享中斷';

  @override
  String get readyPowerSave => '省電模式已開啟';

  @override
  String get chatPhoto => '照片';

  @override
  String get chatVoice => '語音訊息';

  @override
  String get chatTakePhoto => '拍照';

  @override
  String get chatPickPhoto => '從相簿選擇';

  @override
  String get chatPhotoFailed => '無法傳送這張照片';

  @override
  String get chatMicDenied => '無法使用麥克風，請檢查權限';

  @override
  String get chatVoiceDiscard => '捨棄錄音';

  @override
  String get chatMediaFailed => '無法載入，點選重試';

  @override
  String chatNewMarker(String name) {
    return '新標記：$name';
  }

  @override
  String get chatRetry => '未送出，點選重試';

  @override
  String get chatPending => '傳送中';

  @override
  String get chatSent => '已送出';

  @override
  String get chatHostOnly => '目前只有開場者能在這裡發言';

  @override
  String get chatReply => '回覆';

  @override
  String get chatCopy => '複製';

  @override
  String get chatPin => '置頂';

  @override
  String get chatUnpin => '取消置頂';

  @override
  String get chatNewGroup => '建立群組';

  @override
  String get chatGroupName => '群組名稱';

  @override
  String get chatGroupCreate => '建立';

  @override
  String chatGroupSize(int count) {
    return '$count 位成員';
  }

  @override
  String unitBattery(int percent) {
    return '電量 $percent%';
  }

  @override
  String get rosterNoPosition => '尚無位置';

  @override
  String get lobbyPlayerSessions => '玩家自辦';

  @override
  String get lobbyRequestJoin => '申請加入';

  @override
  String get lobbyRequestJoinHint => '由開場者決定誰能加入，NexTAK 不驗證開場者的身分。';

  @override
  String alertJoinRequest(String name) {
    return '$name 想加入你的場次';
  }

  @override
  String get lobbyLeaveRoomFirst => '請先離開目前的房間';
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
    return '沒有網路時，離線區域會在下載時使用的底圖上自動使用（$name）。';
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

  @override
  String get takServer => 'TAK Server';

  @override
  String get takHost => '伺服器位址';

  @override
  String get takPort => '埠';

  @override
  String get takUseTls => 'TLS（憑證）';

  @override
  String get takPlainWarning => '明文 TCP 沒有加密，只能在測試網路使用。';

  @override
  String get takVerifyHostname => '比對伺服器名稱';

  @override
  String get takVerifyHostnameHint => '伺服器憑證只含 IP 或其他名稱時關閉；仍會驗證 CA。';

  @override
  String get takCallsign => '呼號';

  @override
  String get takImportPackage => '匯入資料包（.zip）';

  @override
  String get takImportClientCert => '匯入使用者憑證（.p12）';

  @override
  String get takImportCa => '匯入伺服器 CA（truststore .p12 或 .pem）';

  @override
  String takClientCertOk(String subject) {
    return '使用者憑證：$subject';
  }

  @override
  String get takClientCertMissing => '尚未匯入使用者憑證';

  @override
  String takCaOk(int count) {
    return '伺服器 CA：$count 張憑證';
  }

  @override
  String get takCaMissing => '尚未匯入伺服器 CA';

  @override
  String takPasswordFor(String name) {
    return '$name 的密碼';
  }

  @override
  String get takPassword => '密碼';

  @override
  String get ok => '確定';

  @override
  String get takPackageImported => '已匯入資料包';

  @override
  String get takNeedsEnrollment =>
      '此資料包要求以帳號密碼註冊憑證，NexTAK 尚未支援。請向伺服器管理者索取含使用者憑證（.p12）的資料包。';

  @override
  String get takQuicUnsupported => '資料包指定 QUIC，NexTAK 尚未支援，改用 TLS 串流；請確認埠號。';

  @override
  String get takConnect => '連線';

  @override
  String get takDisconnect => '中斷連線';

  @override
  String get takStatusIdle => '未連線';

  @override
  String get takStatusConnecting => '連線中…';

  @override
  String get takStatusConnected => '已連線';

  @override
  String get takStatusRetrying => '連線中斷，重新連線中…';

  @override
  String takServerVersion(String version) {
    return '伺服器版本：$version';
  }

  @override
  String takUnitsOnMap(int count) {
    return '地圖上 $count 個單位';
  }

  @override
  String get takLocationDenied => '未取得定位權限，其他人看不到你的位置。';

  @override
  String get takLocationOff => '定位已關閉，其他人看不到你的位置。';

  @override
  String get takForegroundOnly => '只在 NexTAK 開啟時回報位置。';

  @override
  String get takBackgroundOn => 'NexTAK 在背景也會持續回報位置、接收訊息（通知列會顯示）。';

  @override
  String get bgChannelName => '背景連線';

  @override
  String get bgNotificationTitle => 'NexTAK 正在背景運作';

  @override
  String get bgNotificationTak => '已連線 TAK Server：持續回報位置、接收訊息。';

  @override
  String get bgNotificationMesh => '已連線 Meshtastic 電台：持續回報位置、接收訊息。';

  @override
  String get bgNotificationBoth =>
      '已連線 TAK Server 與 Meshtastic 電台：持續回報位置、接收訊息。';

  @override
  String get chat => '聊天';

  @override
  String get chatAllRooms => '所有聊天室';

  @override
  String get chatHint => '訊息';

  @override
  String get chatSend => '送出';

  @override
  String get chatNotConnected => '連上 TAK Server 才能聊天。';

  @override
  String get chatEmpty => '還沒有訊息';

  @override
  String chatDirectWith(String callsign) {
    return '私訊：$callsign';
  }

  @override
  String get errTakConfigInvalid => '請輸入伺服器位址與埠。';

  @override
  String get errTakNoClientCert => '請先匯入使用者憑證。';

  @override
  String get errTakNoCa => '請先匯入伺服器 CA。';

  @override
  String get errTakPackageInvalid => '不是有效的資料包。';

  @override
  String get errTakPackageNoServer => '資料包內沒有伺服器設定或憑證。';

  @override
  String get errTlsClientCertUnreadable => '無法開啟使用者憑證：密碼錯誤或格式不支援。';

  @override
  String get errTlsClientCertNoKey => '此檔案沒有私鑰，不是使用者憑證。';

  @override
  String get errTlsCaUnreadable => '無法開啟伺服器 CA：密碼錯誤或格式不支援。';

  @override
  String get errTlsCaEmpty => 'CA 檔內沒有憑證。';

  @override
  String get errTlsServerUntrusted => '伺服器憑證不是由匯入的 CA 簽發。';

  @override
  String get errTlsServerNameMismatch => '伺服器名稱與憑證不符。可關閉「比對伺服器名稱」，或改用憑證上的名稱。';

  @override
  String get errTlsServerCertExpired => '伺服器憑證已過期或尚未生效，請檢查本機時間。';

  @override
  String get errTlsClientCertRejected => '伺服器拒絕使用者憑證，可能已撤銷、過期或屬於其他伺服器。';

  @override
  String get errTlsHandshake => 'TLS 交握失敗。';

  @override
  String get errNetResolve => '找不到伺服器位址。';

  @override
  String get errNetConnect => '無法連上伺服器，請檢查位址、埠與網路。';

  @override
  String get errNetTimeout => '連線逾時。';

  @override
  String get errNetClosed => '伺服器關閉了連線。';

  @override
  String get errNetIo => '連線中斷。';

  @override
  String errTakGeneric(String code) {
    return 'TAK 錯誤：$code';
  }

  @override
  String get meshRadio => 'Meshtastic 電台';

  @override
  String get meshUnsupported =>
      '此版本不含 Meshtastic 功能（見 docs/PLATFORM-GAPS.md IOS-08）。';

  @override
  String get meshScan => '搜尋電台';

  @override
  String get meshScanning => '正在搜尋 Meshtastic 電台…';

  @override
  String get meshNoRadios => '尚未找到電台。請打開電台，並先在 Meshtastic App 中斷連線。';

  @override
  String get meshOneClientHint => '一台電台同時只能連一個藍牙 App，請先在 Meshtastic App 中斷連線。';

  @override
  String get meshConnect => '連線';

  @override
  String get meshDisconnect => '中斷連線';

  @override
  String get meshReconnect => '重新連線';

  @override
  String get meshStatusIdle => '未連線';

  @override
  String get meshStatusConnecting => '連線中…';

  @override
  String get meshStatusHandshaking => '讀取電台設定中…';

  @override
  String get meshStatusReady => '已連線';

  @override
  String get meshStatusReconnecting => '連線中斷，重試中…';

  @override
  String meshFirmware(String version) {
    return '韌體 $version';
  }

  @override
  String meshTakVersion(int version) {
    return 'TAK 封包：V$version';
  }

  @override
  String get meshRegion => 'LoRa 區域';

  @override
  String get meshRegionUnset => '尚未設定區域：選擇前電台不會發射。';

  @override
  String get meshRegionHint => '請確認區域與功率符合當地法規。';

  @override
  String get meshDeviceRole => '電台角色';

  @override
  String get meshRoleClient => '一般（預設）';

  @override
  String get meshRoleClientMute => '一般，不轉發';

  @override
  String get meshRoleTak => 'TAK（有 ATAK 隊友時）';

  @override
  String get meshRoleTakTracker => 'TAK 追蹤器（車輛、信標）';

  @override
  String get meshRoleHint => '更改角色後電台會重新開機。TAK 角色會一併寫入你的隊伍色與職務。';

  @override
  String get meshReportInterval => '位置廣播間隔';

  @override
  String meshIntervalSeconds(int count) {
    return '$count 秒';
  }

  @override
  String meshIntervalMinutes(int count) {
    return '$count 分鐘';
  }

  @override
  String get meshReportHint => '間隔越短，越佔用頻道也越耗電。';

  @override
  String meshPreset(String preset) {
    return '調變預設值：$preset';
  }

  @override
  String meshChannel(String name) {
    return '頻道：$name';
  }

  @override
  String get meshChannelDefault => '（預設）';

  @override
  String get meshPublicKeyWarning => '此頻道使用公開的預設金鑰：同頻道任何人都看得到你的位置與訊息。';

  @override
  String get meshJoinChannel => '加入頻道';

  @override
  String get meshScanQr => '掃描 QR code';

  @override
  String get meshQrFromImage => '從圖片讀取 QR code';

  @override
  String get meshPasteUrl => '貼上頻道網址';

  @override
  String get meshNoQr => '圖片中找不到 QR code。';

  @override
  String get meshJoinConfirmTitle => '加入這個頻道？';

  @override
  String get meshJoinReplace => '取代';

  @override
  String get meshJoinAdd => '加入為次要頻道';

  @override
  String meshJoinLoraWarning(String region, String preset) {
    return '「取代」會把電台 LoRa 設定改成 $region $preset，否則聽不到對方。';
  }

  @override
  String get meshWritten => '已寫入電台，電台可能會重新開機並自動重連。';

  @override
  String get meshShareChannel => '分享頻道';

  @override
  String get meshShareHint => '網址含頻道金鑰，只給隊友看，避免被拍照。';

  @override
  String get meshCopy => '複製網址';

  @override
  String get meshCopied => '已複製';

  @override
  String get meshSetName => '把電台名稱設成我的呼號';

  @override
  String meshNodes(int count) {
    return 'Mesh 節點（$count）';
  }

  @override
  String meshHops(int count) {
    return '$count 跳';
  }

  @override
  String meshUndecodable(int count) {
    return '收到 $count 個無法解讀的 TAK 封包';
  }

  @override
  String get errMeshNotReady => '電台尚未連線完成。';

  @override
  String get errMeshChannelUrlInvalid => '不是有效的 Meshtastic 頻道網址。';

  @override
  String get errMeshNoFreeChannel => '電台沒有空的頻道位置，請改用「取代」。';

  @override
  String get errMeshTooLarge => '內容太長，Mesh 單則上限 200 位元組。';

  @override
  String get errBleOff => '藍牙未開啟。';

  @override
  String get errBleUnsupported => '此裝置不支援藍牙低功耗（BLE）。';

  @override
  String get errBlePermissionDenied => '未取得藍牙權限。';

  @override
  String get errBleConnectFailed => '無法連線到電台，請確認沒有其他 App 正連著它。';

  @override
  String get errBleConnectionLost => '與電台的連線中斷。';

  @override
  String get errBleScanFailed => '藍牙搜尋失敗。';

  @override
  String errMeshGeneric(String code) {
    return 'Mesh 錯誤：$code';
  }

  @override
  String get navigation => '導航';

  @override
  String get navHere => '導航到這裡';

  @override
  String get navModeDrive => '開車';

  @override
  String get navModeWalk => '步行';

  @override
  String get navPlanning => '規劃路線中…';

  @override
  String get navStart => '開始導航';

  @override
  String get navStop => '結束導航';

  @override
  String get navClose => '關閉';

  @override
  String get navArrivedTitle => '已抵達目的地';

  @override
  String navSummary(String distance, String duration) {
    return '$distance · $duration';
  }

  @override
  String navEta(String time) {
    return '預計 $time 抵達';
  }

  @override
  String get navSourceOffline => '離線道路資料';

  @override
  String get navSourceOnline => '線上路線';

  @override
  String get navSharing => '已分享給隊友';

  @override
  String get navShareToggle => '分享路線與預計抵達時間給隊友';

  @override
  String get navShareHint => '經 TAK Server 與 Mesh 送出；ATAK 使用者看到的是一條路線。';

  @override
  String get navAutoRemove => '抵達或結束導航後，從隊友地圖撤除路線';

  @override
  String get navArriveRadius => '抵達判定距離';

  @override
  String get navVoice => '語音提示';

  @override
  String get navOfflineOnly => '只用離線道路資料';

  @override
  String get navOfflineOnlyHint => '即使沒有涵蓋路線的離線道路資料，也不使用線上路線服務。';

  @override
  String get navLongPressHint => '提示：在地圖任一處長按，可直接導航過去或放標記。';

  @override
  String get navRerouted => '已重新規劃路線';

  @override
  String get navArrived => '已抵達目的地';

  @override
  String get navActionDepart => '出發';

  @override
  String get navActionArrive => '抵達目的地';

  @override
  String navActionRoundabout(int exit) {
    return '在圓環從第 $exit 個出口離開';
  }

  @override
  String get navActionRampOn => '駛入匝道';

  @override
  String get navActionRampOff => '駛離出口匝道';

  @override
  String get navActionMerge => '匯入主線';

  @override
  String get navActionKeepLeft => '靠左';

  @override
  String get navActionKeepRight => '靠右';

  @override
  String get navActionContinue => '直行';

  @override
  String get navActionSlightLeft => '稍微向左';

  @override
  String get navActionLeft => '左轉';

  @override
  String get navActionSharpLeft => '向左急轉';

  @override
  String get navActionSlightRight => '稍微向右';

  @override
  String get navActionRight => '右轉';

  @override
  String get navActionSharpRight => '向右急轉';

  @override
  String get navActionUTurn => '迴轉';

  @override
  String navOnto(String action, String road) {
    return '$action進入$road';
  }

  @override
  String navInDistance(String distance, String instruction) {
    return '$distance後$instruction';
  }

  @override
  String distanceMeters(int meters) {
    return '$meters 公尺';
  }

  @override
  String distanceKm(String km) {
    return '$km 公里';
  }

  @override
  String durationMinutes(int minutes) {
    return '$minutes 分';
  }

  @override
  String durationHoursMinutes(int hours, int minutes) {
    return '$hours 小時 $minutes 分';
  }

  @override
  String teamRouteInfo(String name, String time, String distance) {
    return '$name：預計 $time 抵達，剩 $distance';
  }

  @override
  String teamRouteNoProgress(String name) {
    return '$name（路線）';
  }

  @override
  String get routingData => '離線道路資料';

  @override
  String get routingDataHint => '手機內的道路資料可在沒有網路時規劃開車與步行路線。';

  @override
  String get routingDownloadView => '下載目前地圖畫面的道路';

  @override
  String get routingImportPbf => '匯入 .osm.pbf 檔';

  @override
  String get routingImportPbfHint => '完全離線時使用：把手邊的 PBF 檔裁切成目前地圖畫面的範圍。';

  @override
  String get routingAreaName => '區域名稱';

  @override
  String routingDefaultName(String date) {
    return '道路 $date';
  }

  @override
  String get routingPhaseIndex => '尋找下載區域…';

  @override
  String routingPhaseDownload(String source) {
    return '下載 $source 道路資料…';
  }

  @override
  String get routingPhaseWays => '讀取道路…';

  @override
  String get routingPhaseNodes => '讀取座標…';

  @override
  String get routingPhaseBuild => '建立路線資料…';

  @override
  String routingAreaInfo(String size, String source) {
    return '$size · $source';
  }

  @override
  String get routingNoAreas => '尚未下載離線道路資料。';

  @override
  String get routingDownloadNote =>
      '手機會下載包含畫面的整個區域（例如整個國家，數百 MB），只留下畫面內的道路，其餘刪除。建議使用 Wi-Fi。';

  @override
  String routingDeleteConfirm(String name) {
    return '刪除道路資料「$name」？';
  }

  @override
  String get bgNotificationNav => '導航中：持續追蹤路線。';

  @override
  String get errRouteNoLocation => '無法取得目前位置，請開啟定位後再試。';

  @override
  String get errRouteNoData => '沒有涵蓋這條路線的離線道路資料。請下載道路資料，或關閉「只用離線道路資料」。';

  @override
  String get errRouteNoRoadNear => '起點或終點附近沒有道路。';

  @override
  String get errRouteNotFound => '找不到兩點之間的路線。';

  @override
  String get errRouteOnlineFailed => '連不上線上路線服務。';

  @override
  String get errRouteOnlineNoRoute => '線上路線服務找不到路線。';

  @override
  String get errRouteOnlineInvalid => '線上路線服務回傳的資料無效。';

  @override
  String get errRouteAreaTooLarge => '範圍太大（最多 3°×3°），請放大地圖後再試。';

  @override
  String get errRouteEmptyArea => '這個範圍內沒有道路。';

  @override
  String get errRouteNoRegion => '沒有可下載的區域涵蓋這個範圍。';

  @override
  String get errRouteDownloadFailed => '下載失敗，請檢查網路後再試。';

  @override
  String get errRouteCancelled => '已取消。';

  @override
  String get errRoutePbfInvalid => '不是有效的 .osm.pbf 檔。';

  @override
  String get errRouteDataInvalid => '道路資料檔已損壞，請刪除後重新下載。';

  @override
  String get errRouteIo => '無法在手機上讀寫道路資料。';

  @override
  String errRouteGeneric(String code) {
    return '路線錯誤（$code）';
  }

  @override
  String get aboutAndUpdates => '關於與更新';

  @override
  String updVersion(String version) {
    return '版本 $version';
  }

  @override
  String get updVersionUnknown => '版本不明';

  @override
  String get updCheckNow => '檢查更新';

  @override
  String get updChecking => '正在檢查更新…';

  @override
  String get updUpToDate => '已是最新版。';

  @override
  String get updAvailableTitle => '有新版本';

  @override
  String updAvailable(String version, String current) {
    return 'NexTAK $version 已發佈（目前是 $current）。';
  }

  @override
  String get updDownloadInstall => '下載並安裝';

  @override
  String get updLater => '稍後';

  @override
  String updDownloading(String percent) {
    return '下載中… $percent%';
  }

  @override
  String get updDownloadingUnknown => '下載中…';

  @override
  String get updInstall => '安裝';

  @override
  String get updInstalling => '請依 Android 安裝畫面完成更新，更新後 NexTAK 會重新開啟。';

  @override
  String get updNeedsPermission => '請在剛開啟的畫面允許 NexTAK 安裝應用程式，回來後再按「安裝」。';

  @override
  String get updAutoCheck => 'App 啟動時檢查更新';

  @override
  String get updAutoCheckHint => '只向 GitHub 送一個小請求；離線時失敗不會提示。';

  @override
  String updLastChecked(String time) {
    return '上次檢查：$time';
  }

  @override
  String get updReleaseNotes => '更新內容';

  @override
  String updSource(String url) {
    return '新版與原始碼：$url';
  }

  @override
  String updUnsupported(String url) {
    return 'App 內更新目前只支援 Android，請到 $url 取得新版。';
  }

  @override
  String get updLicenses => '開放原始碼授權';

  @override
  String get updErrNetwork => '連不到 GitHub，請檢查網路後再試。';

  @override
  String get updErrNoRelease => '還沒有發佈任何正式版。';

  @override
  String updErrNoCompatibleBuild(String version) {
    return '$version 版沒有適用這台裝置的安裝檔。';
  }

  @override
  String get updErrNoChecksum => '這個版本沒有提供校驗值，為了安全不安裝。';

  @override
  String get updErrDownload => '下載失敗，請檢查網路後再試。';

  @override
  String get updErrHashMismatch => '下載的檔案損壞或被竄改，已刪除，請再試一次。';

  @override
  String get updErrNotApk => '下載的檔案不是有效的 NexTAK 安裝檔。';

  @override
  String get updErrWrongPackage => '下載的檔案是別的 App，沒有安裝。';

  @override
  String get updErrNotNewer => '下載的版本沒有比目前安裝的新。';

  @override
  String updErrSignatureMismatch(String url) {
    return '目前這個 NexTAK 不是用正式發佈金鑰簽署的（例如測試版），Android 無法直接更新。請先解除安裝 NexTAK 一次，再從 $url 安裝最新版。設定與匯入的檔案會清除。';
  }

  @override
  String get updErrInstallFailed => '無法開啟 Android 安裝畫面。';

  @override
  String get settings => '設定';

  @override
  String get language => '語言';

  @override
  String get languageSystem => '跟隨系統';

  @override
  String languageSystemCurrent(String language) {
    return '跟隨系統（目前：$language）';
  }

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTraditionalChinese => '繁體中文';

  @override
  String get languageNote => '不論這裡選哪種語言，送給其他 TAK App 的回報與訊息一律使用標準英文縮寫。';

  @override
  String get errCotXml => 'CoT 訊息不是有效的 XML。';

  @override
  String get errCotMissingEvent => 'CoT 訊息缺少 <event> 元素。';

  @override
  String get errCotMissingAttribute => 'CoT 訊息缺少必要欄位。';

  @override
  String get errCotMissingPoint => 'CoT 訊息缺少位置（<point>）。';

  @override
  String get errCotInvalidValue => 'CoT 訊息含有無效的值。';

  @override
  String errCotGeneric(String code) {
    return 'CoT 錯誤：$code';
  }

  @override
  String get takTeam => '隊伍顏色';

  @override
  String get takRole => '職務';

  @override
  String get takTeamHint => 'TAK App 與 Mesh 上的隊友會看到這個顏色與職務，請與同隊使用相同顏色。';

  @override
  String get teamWhite => '白';

  @override
  String get teamYellow => '黃';

  @override
  String get teamOrange => '橘';

  @override
  String get teamMagenta => '洋紅';

  @override
  String get teamRed => '紅';

  @override
  String get teamMaroon => '栗紅';

  @override
  String get teamPurple => '紫';

  @override
  String get teamDarkBlue => '深藍';

  @override
  String get teamBlue => '藍';

  @override
  String get teamCyan => '青';

  @override
  String get teamTeal => '藍綠';

  @override
  String get teamGreen => '綠';

  @override
  String get teamDarkGreen => '深綠';

  @override
  String get teamBrown => '棕';

  @override
  String get roleTeamMember => '隊員';

  @override
  String get roleTeamLead => '小隊長';

  @override
  String get roleHq => '指揮部（HQ）';

  @override
  String get roleSniper => '狙擊手';

  @override
  String get roleMedic => '醫護兵';

  @override
  String get roleForwardObserver => '前進觀測員';

  @override
  String get roleRto => '無線電員（RTO）';

  @override
  String get roleK9 => '軍犬（K9）';

  @override
  String unitTeamRole(String team, String role) {
    return '$team・$role';
  }

  @override
  String get markerAddHere => '在這裡放標記';

  @override
  String get markerNew => '新增標記';

  @override
  String get markerEdit => '編輯標記';

  @override
  String get markerName => '名稱';

  @override
  String get markerRemarks => '備註';

  @override
  String get markerSave => '儲存';

  @override
  String get markerFriendly => '友軍';

  @override
  String get markerHostile => '敵軍';

  @override
  String get markerNeutral => '中立';

  @override
  String get markerUnknown => '不明';

  @override
  String markerDeleteConfirm(String name) {
    return '刪除「$name」？隊友地圖上的也會一起移除。';
  }

  @override
  String markerBy(String callsign) {
    return '由 $callsign 放置';
  }

  @override
  String get markerShared => '已分享給連線中的隊友';

  @override
  String get markerLocalOnly => '已存在這支手機；連上 TAK Server 或電台後會自動分享';

  @override
  String get navHereDrive => '開車到這裡';

  @override
  String get navHereWalk => '步行到這裡';

  @override
  String get exercise => '演練';

  @override
  String get exerciseCreate => '建立演練（我是裁判）';

  @override
  String get exerciseJoin => '掃描加入演練';

  @override
  String get exerciseName => '演練名稱';

  @override
  String get exerciseReviveTime => '救援時間';

  @override
  String get exerciseBleedOut => '倒地後判定陣亡';

  @override
  String get exerciseBleedOutOff => '不限時';

  @override
  String get exerciseCreateHint => '救援時間與陣亡時間全場統一。只有這台裝置能做裁判判定。';

  @override
  String get exerciseJoinQr => '加入演練 QR code';

  @override
  String get exerciseJoinQrHint => '隊員掃描加入；掃描的人不會取得裁判權限。';

  @override
  String get exerciseYouAreReferee => '你是裁判';

  @override
  String exerciseSettingsSummary(String revive, String bleed) {
    return '救援 $revive・陣亡 $bleed';
  }

  @override
  String exerciseMyState(String state) {
    return '我的狀態：$state';
  }

  @override
  String get casualtyAlive => '可行動';

  @override
  String get casualtyDowned => '倒地';

  @override
  String get casualtyReviving => '救援中';

  @override
  String get casualtyKia => '陣亡';

  @override
  String get exerciseMarkDowned => '我倒地了';

  @override
  String get exerciseMarkDownedConfirm =>
      '確定標記自己倒地？之後只能由隊友掃你的 QR code 或裁判讓你恢復。';

  @override
  String get exerciseScanRevive => '掃描救援隊友';

  @override
  String exerciseReviveStarted(String time) {
    return '開始救援：$time';
  }

  @override
  String get exerciseScanInvalid => '這不是 NexTAK 救援 QR code。';

  @override
  String get exerciseScanOther => '對方在另一場演練。';

  @override
  String get exerciseScanSelf => '不能救自己。';

  @override
  String get exerciseScanNotAlive => '你要能行動才能救人。';

  @override
  String get exerciseNotJoined => '請先加入演練。';

  @override
  String get exerciseJoinInvalid => '這不是 NexTAK 演練 QR code。';

  @override
  String get exerciseLeave => '離開演練';

  @override
  String get exerciseLeaveConfirm => '確定離開演練？本機的演練狀態會清除。';

  @override
  String get exercisePlayers => '隊員';

  @override
  String get exerciseRefDown => '判定倒地';

  @override
  String get exerciseRefKia => '判定陣亡';

  @override
  String get exerciseRefRestore => '恢復行動';

  @override
  String get exerciseLog => '紀錄';

  @override
  String get exerciseLogRevive => '掃描救援';

  @override
  String get exerciseDownedTitle => '你已倒地';

  @override
  String exerciseDownedHint(String time) {
    return '請隊友掃描這個 QR code，掃描後 $time 恢復行動。';
  }

  @override
  String exerciseBleedOutIn(String time) {
    return '$time 後判定陣亡';
  }

  @override
  String exerciseRevivingIn(String time) {
    return '$time 後恢復行動';
  }

  @override
  String get exerciseKiaHint => '只有裁判能讓你恢復行動。';

  @override
  String exerciseRescuing(String name, String time) {
    return '救援 $name：剩 $time';
  }

  @override
  String durationSeconds(int count) {
    return '$count 秒';
  }

  @override
  String get exerciseMe => '我';

  @override
  String get navLinks => '連線';

  @override
  String get navMore => '更多';

  @override
  String get markAtCrosshair => '標記';

  @override
  String get locateMe => '我的位置';

  @override
  String get view3d => '3D 檢視（OpenFreeMap Liberty 底圖顯示建物高度；也可兩指上下拖曳傾斜）';

  @override
  String get view2d => '平面檢視';

  @override
  String get locationUnavailable => '尚未取得定位。請確認定位已開啟並允許 NexTAK 使用。';

  @override
  String get devTools => '開發者工具';

  @override
  String get devToolsNote => '排查問題用的自我測試，平常不需要使用。';

  @override
  String get settingsLinks => '連線';

  @override
  String get settingsMap => '地圖';

  @override
  String get updateAvailableShort => '有新版本';

  @override
  String get meshNeedsRegionShort => '已連線，尚未設定地區';

  @override
  String get linksNote => 'TAK Server 與 Mesh 可以同時連線，兩邊的隊友都顯示在同一張地圖上。';

  @override
  String get navCenterDrive => '開車到準星位置';

  @override
  String get navCenterWalk => '步行到準星位置';

  @override
  String get navToMarker => '前往我的標記';

  @override
  String get navSettingsAndData => '導航設定與離線道路';

  @override
  String get emergency => '緊急求救';

  @override
  String get emergencyAlert911 => '求救（911）';

  @override
  String get emergencyInContact => '接敵';

  @override
  String get emergencyRingTheBell => '全體警報';

  @override
  String get emergencyGeofence => '越過警戒區';

  @override
  String get emergencyCustom => '緊急狀況';

  @override
  String get emergencyHint => '長按送出。取消前每 30 秒帶目前位置重送，ATAK 隊友也看得到。';

  @override
  String emergencyActive(String kind) {
    return '發送中：$kind';
  }

  @override
  String get emergencyCancel => '取消警報';

  @override
  String get emergencyIncoming => '隊友警報';

  @override
  String emergencyFrom(String callsign, String kind) {
    return '$callsign：$kind';
  }

  @override
  String get emergencyNoLink => '目前沒有連線，連上 TAK Server 或 Mesh 後立刻送出。';

  @override
  String get emergencyDismiss => '清除';

  @override
  String get emergencyNone => '目前沒有警報。';

  @override
  String get emergencyNotDelivered => '警報沒有送到任何網路。Mesh 需要 TAK（V2）網路，請檢查連線。';

  @override
  String get emergencyNoPosition => '位置不明';

  @override
  String get missionTitle => '任務';

  @override
  String get missionNotStarted => '尚未開始';

  @override
  String missionRunning(String remaining) {
    return '進行中，剩 $remaining';
  }

  @override
  String get missionEnded => '已結束';

  @override
  String get missionFree => '未設定時限（裁判尚未開始任務）';

  @override
  String get missionScan => '掃描任務目標';

  @override
  String get missionScores => '得分';

  @override
  String missionClaimLine(String name, String who, int points) {
    return '$name：$who（+$points）';
  }

  @override
  String get missionStart => '開始任務';

  @override
  String get missionEnd => '結束任務';

  @override
  String get missionLimit => '時限';

  @override
  String get missionObjectives => '目標（印出 QR code 放到現場）';

  @override
  String get missionAddObjective => '新增目標';

  @override
  String get missionObjectiveName => '名稱（例如：機密資料、抓到目標人物）';

  @override
  String get missionPoints => '分數';

  @override
  String get missionObjectiveQrHint =>
      '把這個 QR code 印出或顯示在目標處（抓人任務就交給被抓的人帶著），隊員掃描後取得目標。';

  @override
  String get missionRemove => '從清單移除';

  @override
  String missionClaimed(String name, int points) {
    return '取得「$name」（+$points）';
  }

  @override
  String get missionForged => '不是本場演練的有效目標';

  @override
  String get missionNotStartedYet => '任務尚未開始';

  @override
  String get missionAlreadyEnded => '任務已結束';

  @override
  String get missionAlreadyTaken => '這個目標已經被取得';

  @override
  String missionLogClaim(String name) {
    return '取得「$name」';
  }

  @override
  String get missionLogUpdate => '任務時間更新';

  @override
  String get missionNoClaims => '還沒有人取得目標';

  @override
  String get missionClaimSent => '已送出，等待裁判確認。';

  @override
  String missionPending(int count) {
    return '$count 個目標等待裁判確認';
  }

  @override
  String missionLogApply(String name) {
    return '申請「$name」';
  }

  @override
  String get importMapText => '從網址或文字匯入';

  @override
  String get importMapTextSubtitle => '貼上地圖來源或圖資包的網址，或 XML 內容';

  @override
  String get importMapTextHint => 'https://… 或 <customMapSource>…';

  @override
  String get importMapQr => '掃描地圖來源 QR code';

  @override
  String get importMapQrSubtitle => '隊友 NexTAK 分享的，或內含網址的 QR code';

  @override
  String get shareMapSource => '分享地圖來源';

  @override
  String get shareMapSourceHint => '隊友在「底圖」→「掃描地圖來源 QR code」掃這個即可加入。';

  @override
  String get shareMapSourceTooLong => '這個來源太長，放不進 QR code，請複製 XML 傳給隊友。';

  @override
  String get copyXml => '複製 XML';

  @override
  String get close => '關閉';

  @override
  String get errMapUrlFailed => '無法從這個網址下載';

  @override
  String get errMapUrlTooLarge => '這個網址的檔案太大';

  @override
  String get wipeTitle => '清除本機資料';

  @override
  String get wipeSubtitle => '手機遺失或交出前，刪除憑證與資料';

  @override
  String get wipeIntro => '刪除 NexTAK 存在這支手機上的資料，完成後關閉 App：';

  @override
  String get wipeItemTak => 'TAK Server 設定、憑證與密碼';

  @override
  String get wipeItemMesh => 'Mesh 電台設定與配對的電台';

  @override
  String get wipeItemData => '標記、演練、緊急求救與導航資料，語言與更新設定';

  @override
  String get wipeItemIdentity => '本機裝置 ID 與呼號（下次使用時隊友會看到新的裝置）';

  @override
  String get wipeIncludeMaps => '同時刪除地圖與道路資料';

  @override
  String get wipeIncludeMapsHint => '匯入的圖資、離線地圖區域與離線道路資料。不勾選則保留給下一位使用者。';

  @override
  String get wipeNote =>
      '聊天紀錄不存在手機上。已送到 TAK Server 或隊友的資料無法收回。與電台的藍牙配對請到系統設定移除。';

  @override
  String get wipeStart => '清除並關閉 App';

  @override
  String get wipeRunning => '清除中…';

  @override
  String get wipeConfirmTitle => '確定清除本機資料？';

  @override
  String get wipeConfirmKeepMaps => '將刪除憑證、密碼與所有 NexTAK 資料，保留地圖。無法復原。';

  @override
  String get wipeConfirmAll => '將刪除憑證、密碼、地圖與所有 NexTAK 資料。無法復原。';

  @override
  String get wipeContinue => '繼續';

  @override
  String get wipeFinalTitle => '最後確認';

  @override
  String get wipeFinalBody => '長按下方按鈕開始清除，完成後 App 會關閉。';

  @override
  String get wipeHold => '長按清除';

  @override
  String get keepStaleTitle => '過期單位保留時間';

  @override
  String get keepStaleHint => '久未更新的單位逐漸淡化，過期後再保留這段時間才移除';

  @override
  String durationHours(int n) {
    return '$n 小時';
  }

  @override
  String unitUpdatedAgo(int minutes) {
    return '$minutes 分鐘前更新';
  }

  @override
  String unitStale(int minutes) {
    return '已過期（$minutes 分鐘前更新）';
  }

  @override
  String get coordDegrees => '十進位度';

  @override
  String get coordDegreesMinutes => '度、分';

  @override
  String get coordDegreesMinutesSeconds => '度、分、秒';

  @override
  String get coordTwd97 => 'TWD97（二度分帶）';

  @override
  String get coordFormat => '座標格式';

  @override
  String get coordNotAvailable => '此位置不適用';

  @override
  String get crosshairCoordinates => '準星座標（點一列改為顯示格式）';

  @override
  String get gotoCoordinate => '前往座標';

  @override
  String get gotoCoordinateHint => '經緯度、MGRS、UTM 或 TWD97';

  @override
  String get gotoCoordinateInvalid => '無法辨識的座標';

  @override
  String get gotoAction => '前往';

  @override
  String get markHere => '在這裡放標記';

  @override
  String get copy => '複製';

  @override
  String get copied => '已複製';

  @override
  String get tracks => '移動軌跡';

  @override
  String get tracksShowOnMap => '在地圖顯示軌跡';

  @override
  String get tracksRetention => '軌跡保留時間';

  @override
  String get tracksRetentionHint => '自己的軌跡重開 App 仍保留；隊友的軌跡只在 App 執行期間';

  @override
  String get tracksEmpty => '還沒有軌跡。開啟定位時記錄自己的軌跡，連線時記錄隊友的軌跡。';

  @override
  String get trackMine => '我的軌跡';

  @override
  String trackSummary(String km, int points) {
    return '$km 公里・$points 點';
  }

  @override
  String get trackExport => '匯出 GPX';

  @override
  String get trackClear => '清除軌跡';

  @override
  String get trackExported => '已匯出軌跡';

  @override
  String get trackExportFailed => '無法匯出軌跡';

  @override
  String get measureFromHere => '從這裡量測距離方位';

  @override
  String measureInfo(String distance, String bearing, String eta) {
    return '$distance・$bearing・步行 $eta';
  }

  @override
  String get measurePin => '固定';

  @override
  String get measureRemove => '移除';

  @override
  String get houndStart => '追蹤';

  @override
  String get houndStop => '停止';

  @override
  String houndLost(String name) {
    return '$name：位置已消失';
  }

  @override
  String houndNoFix(String name) {
    return '$name：沒有自己的位置';
  }

  @override
  String houndArrived(String name) {
    return '已接近 $name';
  }

  @override
  String get geofence => '電子圍籬';

  @override
  String get geofences => '電子圍籬';

  @override
  String get geofenceHowTo =>
      '在地圖上長按即可在該處建立圓形圍籬，或用準星一點一點畫多邊形。自己（或隊友）進入、離開時會提醒。';

  @override
  String geofenceDefaultName(int n) {
    return '圍籬 $n';
  }

  @override
  String get fenceName => '名稱';

  @override
  String get fenceRadius => '半徑';

  @override
  String get fenceTrigger => '提醒時機';

  @override
  String get fenceTriggerEnter => '進入時';

  @override
  String get fenceTriggerExit => '離開時';

  @override
  String get fenceTriggerBoth => '進入或離開';

  @override
  String get fenceMonitor => '監看';

  @override
  String get fenceMonitorSelf => '只有自己';

  @override
  String get fenceMonitorEveryone => '自己與隊友';

  @override
  String get fenceNotifyTeam => '通知隊友';

  @override
  String get fenceNotifyTeamHint => '自己觸發時，隊友（NexTAK 與 ATAK）會收到圍籬警報';

  @override
  String fenceCircle(String radius) {
    return '圓形 $radius';
  }

  @override
  String fencePolygon(int n) {
    return '多邊形 $n 點';
  }

  @override
  String get fenceCircleHere => '在這裡建立圓形圍籬';

  @override
  String get fencePolygonHere => '從這裡畫多邊形圍籬';

  @override
  String fenceDraft(int n) {
    return '圍籬：$n 點。移動準星後加入頂點。';
  }

  @override
  String get fenceAddPoint => '加入頂點';

  @override
  String get fenceFinish => '完成';

  @override
  String get fenceYou => '你';

  @override
  String fenceEntered(String who, String fence) {
    return '$who 進入 $fence';
  }

  @override
  String fenceExited(String who, String fence) {
    return '$who 離開 $fence';
  }

  @override
  String get save => '儲存';

  @override
  String get edit => '編輯';

  @override
  String get dataPackage => '資料包';

  @override
  String get dataPackageHint =>
      '把標記與繪圖打包成 TAK 相容的 ZIP，交給 ATAK 或隊友；也可以匯入收到的資料包。';

  @override
  String get dataPackageImport => '匯入資料包';

  @override
  String get dataPackageName => '資料包名稱';

  @override
  String get dataPackageNoMarkers => '還沒有標記或繪圖。長按地圖可新增。';

  @override
  String get dataPackageExport => '匯出所選';

  @override
  String dataPackageExported(int count) {
    return '已匯出 $count 個項目';
  }

  @override
  String get dataPackageExportFailed => '無法建立資料包';

  @override
  String dataPackageNothing(int skipped) {
    return '資料包裡沒有可用的標記或繪圖（$skipped 項不支援）';
  }

  @override
  String dataPackageImportConfirm(int markers, int skipped) {
    return '要匯入 $markers 個項目嗎？$skipped 項不支援，會略過。';
  }

  @override
  String get importAction => '匯入';

  @override
  String dataPackageImported(int count) {
    return '已匯入 $count 個項目';
  }

  @override
  String get dataPackageImportFailed => '不是可讀取的資料包';

  @override
  String get photoMarker => '拍照標記';

  @override
  String get photoTake => '拍照';

  @override
  String get photoChoose => '從相簿選擇';

  @override
  String get photoFailed => '無法取得照片，請檢查相機與相片權限。';

  @override
  String get photoAtExif => '已放在照片的拍攝位置';

  @override
  String get photoAtMe => '照片沒有拍攝位置，已放在你目前的位置';

  @override
  String get photoAtCrosshair => '照片沒有拍攝位置，已放在地圖準星';

  @override
  String get markerPhotoAdd => '加入照片';

  @override
  String get markerPhotoReplace => '更換照片';

  @override
  String get markerPhotoRemove => '移除照片';

  @override
  String get markerPhotoRemoveConfirm => '要移除這個標記的照片嗎？標記會保留。';

  @override
  String get casualty => '傷患回報';

  @override
  String get casualtyMine => '我的傷患';

  @override
  String get casualtyReceived => '收到的';

  @override
  String get casualtyNew => '新增傷患';

  @override
  String get casualtyAddHere => '在此新增傷患';

  @override
  String get casualtyEmpty => '沒有傷患。按 + 新增，只有後送等級與搬運方式必填。';

  @override
  String get casualtyReceivedEmpty =>
      '還沒收到傷患回報。TAK 聊天或 Mesh 收到的 MIST、9-Line 會顯示在這裡。';

  @override
  String casualtyNumber(int n) {
    return '傷患 $n';
  }

  @override
  String get casualtyNotSent => '未送出';

  @override
  String casualtySentAt(String time) {
    return '已送出 $time';
  }

  @override
  String get casualtySend => '送出';

  @override
  String get casualtySent => '已經 TAK 聊天與 Mesh（已連線的）送出';

  @override
  String get casualtyNoLink => '沒有連上 TAK Server 或 Mesh 電台，已存在手機上。';

  @override
  String get casualtyIncomplete => '請先選後送等級與搬運方式。';

  @override
  String get casualtyTooLong => '內容太長，Mesh 放不下。請減少傷勢或處置項目。';

  @override
  String get casualtyDeleteConfirm => '要刪除這位傷患嗎？不會通知其他人。';

  @override
  String get casualtyPrecedenceTitle => '後送等級';

  @override
  String get casualtyTransportTitle => '搬運方式';

  @override
  String get casualtyMechanismTitle => 'M 受傷機轉';

  @override
  String get casualtyInjuriesTitle => 'I 傷勢';

  @override
  String get casualtySignsTitle => 'S 生命徵象';

  @override
  String get casualtyTreatmentTitle => 'T 處置';

  @override
  String get casualtyRemarks => '備註';

  @override
  String get casualtyAddInjury => '新增傷勢';

  @override
  String get casualtyEditInjury => '傷勢';

  @override
  String get casualtySide => '左右';

  @override
  String get casualtyLeft => '左';

  @override
  String get casualtyRight => '右';

  @override
  String get casualtyRegionTitle => '部位';

  @override
  String get casualtyInjuryKindTitle => '傷情';

  @override
  String get casualtyOther => '其他';

  @override
  String get casualtyOtherHint => '英文短文字';

  @override
  String get casualtyAvpuTitle => '意識（AVPU）';

  @override
  String get casualtyBreathingTitle => '呼吸';

  @override
  String get casualtyRadialTitle => '橈動脈';

  @override
  String get casualtyRadialYes => '摸得到';

  @override
  String get casualtyRadialNo => '摸不到';

  @override
  String get casualtyRr => '呼吸次數／分';

  @override
  String get casualtyHr => '脈搏／分';

  @override
  String get casualtyTqSite => '止血帶位置';

  @override
  String casualtyTqTime(String time) {
    return '上止血帶 $time';
  }

  @override
  String get casualtyNone => '無';

  @override
  String casualtyFrom(String callsign) {
    return '來自 $callsign';
  }

  @override
  String get casualtyRaw => '原文';

  @override
  String casualtyMist(int seq, int total) {
    return 'MIST $seq/$total';
  }

  @override
  String get nineLine => '9-Line 後送請求';

  @override
  String get nineLineSendFirst => '先送 1–5 行';

  @override
  String get nineLineCancel => '撤回請求';

  @override
  String get nineLineCancelConfirm => '要送出撤回這份 9-Line 嗎？';

  @override
  String get nineLineCancelled => '已送出撤回';

  @override
  String nineLineCreated(String time) {
    return '請求時間 $time';
  }

  @override
  String nineLineLine(int n) {
    return '第 $n 行';
  }

  @override
  String get nineLine1 => '接運點位置（MGRS）';

  @override
  String get nineLine1Here => '用我的位置';

  @override
  String get nineLine2Freq => '頻率';

  @override
  String get nineLine2Call => '呼號';

  @override
  String get nineLine3 => '各等級人數';

  @override
  String get nineLine4 => '特殊裝備';

  @override
  String get nineLine5 => '擔架／行走';

  @override
  String get nineLine6War => '接運點安全';

  @override
  String get nineLine6Peace => '傷型';

  @override
  String get nineLine7 => '接運點標示';

  @override
  String get nineLine8 => '傷患身分類別';

  @override
  String get nineLine9War => '核生化汙染';

  @override
  String get nineLine9Peace => '地形與障礙';

  @override
  String get nineLineCounted => '依傷患清單計算';

  @override
  String get casualtySettings => '傷患回報設定';

  @override
  String get casualtyZulu => '傳出時間用 Zulu（UTC）';

  @override
  String get casualtyZuluHint => '關閉時用本機時區字母（例如 UTC+8 為 H）；非整點時區一律用 Z。';

  @override
  String get casualtyPeacetime => '平時版 9-Line';

  @override
  String get casualtyPeacetimeHint => '第 6、9 行改為傷型與地形文字，不是接運點安全與核生化。';

  @override
  String get casualtyDefaultFreq => '預設頻率（第 2 行）';

  @override
  String get casualtyDefaultCall => '預設呼號（第 2 行）';

  @override
  String casualtyPrecedence(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'urgent': '緊急',
      'urgentSurgical': '緊急手術',
      'priority': '優先',
      'routine': '例行',
      'convenience': '方便',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyTransport(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'litter': '擔架',
      'ambulatory': '可行走',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyMechanism(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'GSW': '槍傷',
      'BLAST': '爆炸',
      'FRAG': '破片',
      'MVC': '車禍',
      'FALL': '墜落',
      'BURN': '燒燙',
      'BLUNT': '鈍挫',
      'STAB': '刺傷',
      'CRUSH': '擠壓',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyRegion(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'HEAD': '頭',
      'FACE': '臉',
      'NECK': '頸',
      'CHEST': '胸',
      'ABD': '腹',
      'PELV': '骨盆',
      'UARM': '上臂',
      'FARM': '前臂',
      'HAND': '手',
      'THIGH': '大腿',
      'LEG': '小腿',
      'FOOT': '足',
      'UBACK': '上背',
      'LBACK': '下背',
      'BUTT': '臀',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyInjury(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'BLEED': '出血',
      'GSW': '槍傷',
      'AMP': '截肢',
      'FX': '骨折',
      'BURN': '燒燙',
      'LAC': '撕裂',
      'PEN': '穿刺',
      'CONT': '挫傷',
      'PAIN': '疼痛',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyTreatment(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'TQ': '止血帶',
      'PD': '加壓包紮',
      'HEMO': '止血敷料',
      'NPA': '鼻咽呼吸道',
      'CS': '胸封',
      'NDC': '針刺減壓',
      'IVIO': '靜脈／骨內',
      'TXA': 'TXA',
      'PAINMED': '止痛',
      'ABX': '抗生素',
      'HYPO': '保暖',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyAvpu(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'alert': '清醒',
      'voice': '對聲音有反應',
      'pain': '對痛有反應',
      'unresponsive': '無反應',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String casualtyBreathing(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'normal': '正常',
      'labored': '困難',
      'absent': '無',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineEquipment(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': '無',
      'B': '吊掛',
      'C': '破拆',
      'D': '呼吸器',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineSecurity(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'N': '無敵情',
      'P': '可能有敵',
      'E': '有敵，需謹慎',
      'X': '需武裝護送',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineMarking(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': '布板',
      'B': '煙火信號',
      'C': '煙',
      'D': '無',
      'E': '其他',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineNationality(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'A': '我方軍人',
      'B': '我方平民',
      'C': '他方軍人',
      'D': '他方平民',
      'E': '戰俘或被拘留者',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String nineLineCbrn(String code) {
    String _temp0 = intl.Intl.selectLogic(code, {
      'N': '核',
      'B': '生',
      'C': '化',
      'other': '$code',
    });
    return '$_temp0';
  }

  @override
  String get shapes => '繪圖';

  @override
  String get shapeDrawHere => '從這裡畫圖';

  @override
  String get shapeLine => '線';

  @override
  String get shapePolygon => '多邊形';

  @override
  String get shapeRectangle => '矩形';

  @override
  String get shapeCircle => '圓形';

  @override
  String get shapeName => '名稱';

  @override
  String get shapeColor => '顏色';

  @override
  String get shapeFill => '半透明填色';

  @override
  String shapeRadius(int m) {
    return '半徑 $m 公尺';
  }

  @override
  String shapePoints(int n) {
    return '$n 點';
  }

  @override
  String get shapeMine => '我畫的';

  @override
  String get shapeTeammate => '隊友';

  @override
  String get shapeFromTeam => '隊友畫的';

  @override
  String get shapeShowReceived => '顯示隊友的圖形';

  @override
  String get shapesEmpty => '還沒有圖形。長按地圖，選「從這裡畫圖」。';

  @override
  String get shapeHideLocal => '從我的地圖移除';

  @override
  String shapeDraftPoints(String kind, int n) {
    return '$kind：$n 點。移動準星後加入頂點。';
  }

  @override
  String shapeDraftSize(String kind) {
    return '$kind：把準星移到對角或邊緣後按完成。';
  }

  @override
  String get shapeAddPoint => '加入頂點';

  @override
  String get shapeFinish => '完成';

  @override
  String get shapeNew => '新增圖形';

  @override
  String shapeDefaultName(String kind, int n) {
    return '$kind $n';
  }

  @override
  String get shapeInvalid => '點數不足，無法建立這種圖形';

  @override
  String get rangeRings => '範圍環';

  @override
  String get rangeRingsHere => '從這裡畫範圍環';

  @override
  String rangeRingCount(int n) {
    return '$n 圈';
  }

  @override
  String get rangeRingSpacing => '每圈間隔';

  @override
  String get rangeRingBearingLines => '每 45° 方位線（靶心）';

  @override
  String get rangeRingFollowSelf => '以我為中心（跟著我移動）';

  @override
  String rangeRingInfo(String spacing, int n, String outer) {
    return '範圍環：每圈 $spacing × $n 圈（最外圈 $outer）';
  }

  @override
  String get rangeRingRemove => '移除';

  @override
  String get rangeRingsClear => '移除所有範圍環';

  @override
  String get alertChannelEmergency => '緊急警報';

  @override
  String get alertChannelGeofence => '電子圍籬警報';

  @override
  String get alertChannelChat => '聊天訊息';

  @override
  String alertEmergencyBody(String callsign) {
    return '$callsign 需要協助，打開 NexTAK 查看位置。';
  }

  @override
  String alertChatRoomTitle(String callsign) {
    return '$callsign（所有聊天室）';
  }

  @override
  String alertChatMore(String title, int count) {
    return '$title（$count 則）';
  }

  @override
  String alertGeofenceBody(String callsign) {
    return '$callsign 進出電子圍籬，打開 NexTAK 查看位置。';
  }

  @override
  String get routePlans => '路線';

  @override
  String get routePlansEmpty => '還沒有路線。長按地圖選「從這裡規劃路線」，或匯入含路線的資料包。';

  @override
  String get routePlanHere => '從這裡規劃路線';

  @override
  String get routePlanName => '路線名稱';

  @override
  String get routePlanNew => '新路線';

  @override
  String routePlanDefaultName(int count) {
    return '路線 $count';
  }

  @override
  String get routePlanShare => '分享給隊友';

  @override
  String get routePlanShareOffline => '請先連上 TAK Server 或電台';

  @override
  String get routePlanNavigate => '導航到終點';

  @override
  String get routePlanShowOnMap => '在地圖上顯示';

  @override
  String routePlanPoints(int count) {
    return '$count 個點';
  }

  @override
  String get routePlanShared => '已分享';

  @override
  String routePlanDraft(int count) {
    return '路線：$count 個點';
  }

  @override
  String routePlanSharedToast(int count) {
    return '已經由 $count 個連線分享路線';
  }

  @override
  String get routePlanSaved => '已儲存路線';

  @override
  String get nightMode => '夜間紅光模式';

  @override
  String get nightModeHint => '整個畫面改成暗紅色，夜間不刺眼、比較不容易暴露位置';

  @override
  String get rollCall => '點名';

  @override
  String get rollCallHint => '在「所有聊天室」請大家回報狀態。隊友一鍵回覆；ATAK 使用者也看得到訊息，可以直接回「OK」。';

  @override
  String get rollCallStart => '發起點名';

  @override
  String get rollCallOffline => '請先連上 TAK Server 或電台';

  @override
  String get rollCallNone => '目前沒有點名。';

  @override
  String rollCallBy(String who, String time) {
    return '$who 於 $time 發起點名';
  }

  @override
  String rollCallAnswered(int answered, int total) {
    return '已回覆 $answered／$total 人';
  }

  @override
  String get rollCallOk => 'OK';

  @override
  String get rollCallNeedSupport => '需要支援';

  @override
  String get rollCallHurt => '受傷';

  @override
  String get rollCallNoReply => '未回覆';

  @override
  String rollCallIncoming(String who) {
    return '$who 發起點名';
  }

  @override
  String get rollCallReplyOk => '回覆 OK';

  @override
  String get aar => '行動後檢討';

  @override
  String get aarHint => '任務期間記錄位置、所有聊天室訊息與緊急警報，之後在地圖上依時間重播。記錄只存在這支手機。';

  @override
  String get aarStart => '開始記錄';

  @override
  String aarStop(String elapsed) {
    return '停止記錄（$elapsed）';
  }

  @override
  String get aarName => '記錄名稱';

  @override
  String aarDefaultName(String date) {
    return '任務 $date';
  }

  @override
  String get aarEmpty => '還沒有記錄。';

  @override
  String get aarLoadFailed => '無法開啟這份記錄';

  @override
  String get aarNoEvents => '這個時間點之前還沒有聊天或警報。';

  @override
  String aarAlert(String callsign, String kind) {
    return '$callsign：$kind';
  }

  @override
  String aarAlertCancelled(String callsign) {
    return '$callsign 取消警報';
  }

  @override
  String get routePlanFollow => '跟隨並回報檢查點';

  @override
  String get routePlanFollowHint => '每個點都是檢查點，到達時自動在所有聊天室回報';

  @override
  String get routePlanFollowStop => '停止跟隨';

  @override
  String routePlanCheckpointReached(int index, String name, String reported) {
    return '已到達「$name」第 $index 檢查點$reported';
  }

  @override
  String routePlanEndReached(String name, String reported) {
    return '已到達「$name」終點$reported';
  }

  @override
  String get routePlanReported => '，已回報隊友';

  @override
  String get chatReceiptDelivered => '已送達';

  @override
  String get chatReceiptRead => '已讀';

  @override
  String get losHere => '通視分析：從我到這裡';

  @override
  String get losTitle => '通視分析';

  @override
  String get losObserverHeight => '我的離地高度（公尺）';

  @override
  String get losTargetHeight => '目標離地高度（公尺）';

  @override
  String get losRecalculate => '重新計算';

  @override
  String get losCalculating => '計算中…';

  @override
  String losDownloading(int done, int total) {
    return '下載高程資料 $done / $total';
  }

  @override
  String get losVisible => '看得到：視線沒有被地形遮蔽。';

  @override
  String losBlocked(String distance) {
    return '被地形遮蔽，遮蔽點離你 $distance。';
  }

  @override
  String losSummary(String distance, int observer, int target, int clearance) {
    return '距離 $distance。地面高程：你 $observer 公尺、目標 $target 公尺。視線最低餘裕 $clearance 公尺。';
  }

  @override
  String get losNote => '高程約 30 公尺解析度，部分含樹木與建物，結果僅供參考。下載過的區域可離線分析。';

  @override
  String get losErrorDownload => '無法下載高程資料。請先在有網路時分析一次這個區域。';

  @override
  String get losErrorTooFar => '距離太遠，通視分析最遠 50 公里。';

  @override
  String get losErrorMissing => '這個區域沒有高程資料。';

  @override
  String losErrorUnknown(String code) {
    return '通視分析失敗（$code）。';
  }

  @override
  String get losNeedFix => '正在等待你的定位。';

  @override
  String get losDownloadTitle => '下載高程資料？';

  @override
  String losDownloadBody(int count) {
    return '需要從 Terrain Tiles on AWS（Amazon S3）下載 $count 張高程圖磚，伺服器會因此知道你與目標附近的區域。下載後這個區域可離線分析。';
  }

  @override
  String get losDownloadOk => '下載';

  @override
  String get losErrorTooManyTiles => '一次需要的高程資料太多，請選近一點的點。';

  @override
  String get losCancelled => '未下載。要分析時再按重新計算。';

  @override
  String get viewshedHere => '可視範圍：從這裡';

  @override
  String get viewshedTitle => '可視範圍';

  @override
  String get viewshedRadius => '半徑';

  @override
  String get viewshedObserverHeight => '觀測點離地高度（公尺）';

  @override
  String get viewshedRun => '顯示';

  @override
  String get viewshedCalculating => '計算可視範圍中…';

  @override
  String viewshedResult(String radius, int percent) {
    return '可視範圍 $radius：$percent% 看得到（綠色看得到、紅色看不到）。';
  }

  @override
  String get viewshedClear => '清除';

  @override
  String get viewshedErrorTooLarge => '半徑太大，可視範圍最大 10 公里。';

  @override
  String get viewshedErrorArea => '太靠近地圖邊緣或 180° 經線，無法計算可視範圍。';

  @override
  String get exposureHere => '從這裡檢查路線暴露';

  @override
  String get exposurePickRoute => '要從這個觀察點檢查哪一條路線？';

  @override
  String get exposureCalculating => '檢查路線暴露中…';

  @override
  String exposureResult(String route, String length, int percent) {
    return '$route：有 $length（$percent%）會被這個點看到（紅色）。';
  }

  @override
  String exposureNone(String route) {
    return '$route：整條路線都不會被這個點看到。';
  }

  @override
  String get exposureOutOfRange => '超過 50 公里的路段未檢查。';

  @override
  String get exportMapFile => '匯出地圖檔';

  @override
  String get exportMapDone => '地圖檔已儲存';

  @override
  String get exportMapFailed => '無法儲存地圖檔';

  @override
  String get exportMapMissing => '找不到地圖檔';

  @override
  String get exportMapUnsupported => '這台裝置不支援儲存大型檔案';

  @override
  String losSummaryPoints(
    String distance,
    int observer,
    int target,
    int clearance,
  ) {
    return '距離 $distance。地面高程：起點 $observer 公尺、終點 $target 公尺。視線最低餘裕 $clearance 公尺。';
  }

  @override
  String losHeightDiff(String diff, String distance) {
    return '高差：終點比起點 $diff 公尺（水平距離 $distance）。';
  }

  @override
  String get elevationHere => '這裡的海拔';

  @override
  String elevationResult(int m) {
    return '海拔約 $m 公尺';
  }

  @override
  String elevationFromYou(String diff) {
    return '與你所在處的高差 $diff 公尺';
  }

  @override
  String get elevationNoData => '這個點沒有高程資料';

  @override
  String get elevationLooking => '查詢海拔中…';

  @override
  String get measureProfile => '高程剖面與高差';

  @override
  String losBlockedPoints(String distance) {
    return '被地形遮蔽，遮蔽點離起點 $distance。';
  }

  @override
  String get hlzHere => '直升機降落區檢查';

  @override
  String get hlzTitle => '直升機降落區';

  @override
  String get hlzDiameter => '降落區直徑';

  @override
  String get hlzCalculating => '計算坡度中…';

  @override
  String get hlzSuitable => '適合：坡度 7° 以內';

  @override
  String get hlzCaution => '注意：坡度 7–15°，降落可能困難';

  @override
  String get hlzUnsuitable => '不適合：坡度超過 15°';

  @override
  String hlzSummary(String max, String mean, int relief, int elevation) {
    return '最大坡度 $max°，平均 $mean°。高低落差 $relief 公尺。海拔 $elevation 公尺。';
  }

  @override
  String hlzNote(int spacing) {
    return '高程資料約 $spacing 公尺解析度，看不到樹木、電線、石塊與建物；降落前須實地確認。';
  }

  @override
  String get hlzMark => '標記為降落區';

  @override
  String get creditsTitle => '開源與資料來源';

  @override
  String get creditsSubtitle => '地圖、道路、高程資料來源與授權';

  @override
  String get creditsIntro => 'NexTAK 是開源軟體，使用下列資料來源。地圖上的小 ⓘ 會顯示目前地圖的來源。';

  @override
  String get creditUsageOsm => '地圖資料、道路與地名';

  @override
  String get creditUsageBasemap => '內建地圖與離線地圖下載';

  @override
  String get creditUsageRouting => '沒有離線道路資料時的線上路線';

  @override
  String get creditUsageRoadData => '離線道路資料下載';

  @override
  String get creditUsageTerrain => '通視、可視範圍、路線暴露、海拔與降落區檢查的高程';

  @override
  String get creditsImported => '你匯入的圖源';

  @override
  String get creditsLicensesHint => 'App 內開源軟體的授權條款';

  @override
  String get navPointer => '方向箭頭';

  @override
  String get navPointerNext => '下一個轉彎';

  @override
  String get navPointerNorthUp => '北方朝上（無指南針）';

  @override
  String navPointerLabel(int deg) {
    return '箭頭指向 $deg 度';
  }

  @override
  String get toolbarEdit => '自訂工具列';

  @override
  String get toolbarReset => '還原預設';

  @override
  String toolbarPinned(int n, int max) {
    return '常駐在工具列（$n/$max）';
  }

  @override
  String get toolbarPinnedHint => '一直顯示在畫面上，拖曳調整順序。';

  @override
  String get toolbarInMore => '收在「更多」裡';

  @override
  String get toolbarFull => '工具列已滿，先移除一個。';

  @override
  String get toolbarPin => '加到工具列';

  @override
  String get toolbarUnpin => '移到「更多」';

  @override
  String get panelOpacity => '面板透明度';

  @override
  String get panelClose => '關閉';

  @override
  String get panelExpand => '全螢幕開啟';

  @override
  String get mapBtnLayers => '圖層';

  @override
  String get mapBtnLocate => '定位';

  @override
  String get linkShortOn => '在線';

  @override
  String get linkShortOff => '離線';

  @override
  String get linkShortWait => '連線中';

  @override
  String get linkShortSetup => '需設定';

  @override
  String get toolGroupComms => '通訊';

  @override
  String get toolGroupMap => '地圖與標記';

  @override
  String get toolGroupOps => '任務與演練';

  @override
  String get toolGroupSystem => '系統';

  @override
  String get mapBtnFollow => '跟隨';

  @override
  String get mapBtnHeading => '朝向';

  @override
  String get mapBtnNorth => '北';

  @override
  String get followTip => '地圖跟著我的位置（再按一下改成依手機朝向旋轉）';

  @override
  String get headingTip => '地圖依手機朝向旋轉（再按一下回到北朝上）';

  @override
  String get northUpTip => '把地圖轉回北朝上';

  @override
  String get headingUnavailable => '這支手機沒有方向感測器，地圖維持北朝上並跟著你的位置。';

  @override
  String get search => '搜尋';

  @override
  String get searchHint => '名稱、呼號或座標';

  @override
  String get searchClear => '清除';

  @override
  String get searchEmpty => '找不到符合的項目';

  @override
  String get searchNothing => '地圖上還沒有東西。可以直接輸入座標跳過去。';

  @override
  String get searchKindCoordinate => '座標';

  @override
  String get searchKindContact => '隊友';

  @override
  String get searchKindMarker => '標記';

  @override
  String get searchKindShape => '圖形';

  @override
  String get searchKindRoute => '路線';

  @override
  String get searchKindFence => '電子圍籬';

  @override
  String get roster => '隊友名單';

  @override
  String get rosterEmpty => '還沒有隊友。連上 TAK Server 或 Mesh 電台後就會出現。';

  @override
  String get unitDirectMessage => '私訊';

  @override
  String get unitNavigateTo => '導航過去';

  @override
  String rosterCount(int n) {
    return '$n 位隊友';
  }

  @override
  String get radialMarker => '標記';

  @override
  String get radialShape => '繪圖';

  @override
  String get radialRings => '範圍環';

  @override
  String get radialMeasure => '量測';

  @override
  String get radialLos => '通視';

  @override
  String get radialWalk => '步行前往';

  @override
  String get lpGroupMark => '標記與繪圖';

  @override
  String get lpGroupMeasure => '量測與地形';

  @override
  String get lpGroupNav => '導航';

  @override
  String get mapLayers => '地圖上顯示';

  @override
  String get layerTeammates => '隊友';

  @override
  String get layerMarkers => '標記';

  @override
  String get layerDrawings => '圖形與圍籬';

  @override
  String get layerRoutes => '路線與軌跡';

  @override
  String get areaSelectHint => '拖曳、縮放地圖並拉動四角，框出要下載的範圍';

  @override
  String get areaSelectNext => '下一步';

  @override
  String get backtrack => '沿軌跡返回';

  @override
  String backtrackName(String time) {
    return '返回 $time';
  }

  @override
  String routeGuideCaption(int n, int total, String name) {
    return '檢查點 $n/$total · $name';
  }

  @override
  String get zoomIn => '放大';

  @override
  String get zoomOut => '縮小';

  @override
  String get noGpsFix => '無 GPS 定位';

  @override
  String get noGpsFixTip => '尚未取得位置，點此定位';

  @override
  String speedKmh(String v) {
    return '$v km/h';
  }

  @override
  String altitudeM(String v) {
    return '$v m';
  }

  @override
  String accuracyM(String v) {
    return '±$v m';
  }

  @override
  String headingTrue(String v) {
    return '$v°T';
  }

  @override
  String get toolbarAtBottom => '直式時工具列放在下方';

  @override
  String get toolbarAtBottomHint => '關閉：與 ATAK 相同在右上；開啟：放在底部，單手好按。';

  @override
  String get quickStatus => '狀態回報';

  @override
  String get quickStatusHint => '按一下就以英文縮寫送到所有聊天室；ATAK 使用者也看得到，也能手打同樣的字回報。';

  @override
  String get qsOk => '正常';

  @override
  String get qsMoving => '移動中';

  @override
  String get qsHolding => '原地待命';

  @override
  String get qsNeedSupport => '需要支援';

  @override
  String get qsContact => '接敵';

  @override
  String get qsRtb => '返回基地';

  @override
  String quickStatusSent(String status) {
    return '已送出：$status';
  }

  @override
  String get room => '房間';

  @override
  String get roomJoinHint => '掃描主辦方或隊友給你的 QR Code 就能加入，不需要帳號。';

  @override
  String get roomCallsign => '呼號';

  @override
  String get roomCallsignHint => '同隊與主辦方看得到';

  @override
  String get roomScan => '掃描入場碼';

  @override
  String get roomEntering => '入場中…';

  @override
  String get roomLeave => '離開房間';

  @override
  String get roomLeaveConfirm => '離開後要再入場，需要新的入場碼。';

  @override
  String get roomStandby => '待命';

  @override
  String get roomActive => '進行中';

  @override
  String get roomNoSide => '等待分隊';

  @override
  String get roomOrganizer => '主辦方';

  @override
  String get roomSide => '隊伍';

  @override
  String get roomState => '狀態';

  @override
  String get roomVenue => '場地';

  @override
  String get roomConnection => '連線';

  @override
  String get roomPrivacy => '場地開的房間：主辦方看得到各隊的位置與所有訊息，包含私訊。';

  @override
  String get roomSideCleared => '換隊時，先前隊伍的位置與訊息會清除。';

  @override
  String get roomLastServer => '進入房間會中斷 TAK Server 連線。';

  @override
  String get errTakInRoom => '請先離開房間，再連線 TAK Server';

  @override
  String get errRoomNotACode => '這不是入場碼';

  @override
  String get errRoomCodeInvalid => '這張入場碼已失效，請主辦方重新發一張。';

  @override
  String get errRoomCodeUsed => '這張入場碼已被另一支手機使用';

  @override
  String get errRoomEnded => '這個場次已結束';

  @override
  String get errRoomFull => '房間已滿';

  @override
  String get errRoomRemoved => '主辦方已將你移出房間';

  @override
  String get errRoomReplaced => '你的入場資格已轉到另一支手機';

  @override
  String get errRoomUnauthorized => '入場資格已失效';

  @override
  String get errRoomServer => '房間服務沒有回應，請再試一次。';

  @override
  String get lobby => '大廳';

  @override
  String get lobbyServer => '大廳位址';

  @override
  String get lobbyLogin => '帳號';

  @override
  String get lobbyLoginHint => '3 到 32 個英數字或 . _ -';

  @override
  String get lobbyPassword => '密碼';

  @override
  String get lobbyPasswordHint => '至少 10 個字元';

  @override
  String get lobbySignIn => '登入';

  @override
  String get lobbyRegister => '建立帳號';

  @override
  String get lobbyHaveAccount => '我已經有帳號';

  @override
  String get lobbySignOut => '登出';

  @override
  String get lobbyDeleteAccount => '刪除帳號';

  @override
  String get lobbyDeleteAccountConfirm => '刪除後無法復原。之後仍可用入場碼進入房間。';

  @override
  String get lobbyIntro => '登入後可以看各場地的房間與人數。用入場碼進房間不需要帳號。';

  @override
  String get lobbyRefresh => '重新整理';

  @override
  String get lobbyEmpty => '目前沒有場地';

  @override
  String get lobbyNoRooms => '目前沒有開放的房間';

  @override
  String get lobbyList => '清單';

  @override
  String get lobbyMap => '地圖';

  @override
  String get lobbyScanHint => '入場碼請向場地櫃台索取';

  @override
  String get lobbyMyVenues => '我管理的場地';

  @override
  String get lobbyAddVenue => '登錄場地';

  @override
  String get venueFee => '費用';

  @override
  String get venueRules => '規則';

  @override
  String get venueIntro => '介紹';

  @override
  String get venueRooms => '房間';

  @override
  String get venueNavigate => '導航';

  @override
  String get venueName => '場地名稱';

  @override
  String get venueArea => '地區';

  @override
  String get venuePosition => '位置（緯度, 經度）';

  @override
  String get venuePositionInvalid => '請輸入緯度與經度，例如 25.03, 121.56';

  @override
  String get venueReverify => '更改名稱或位置後需要重新驗證。';

  @override
  String get venuePending => '等待驗證。通過後才能開房間。';

  @override
  String get venueStaff => '工作人員';

  @override
  String get venueStaffAdd => '新增工作人員';

  @override
  String get venueStaffHint => '工作人員可以發碼、管理房間與玩家。';

  @override
  String get venueOwner => '業者';

  @override
  String get venueRemove => '移除';

  @override
  String get venueTabCodes => '發碼';

  @override
  String get venueTabRooms => '房間';

  @override
  String get venueTabPlayers => '玩家';

  @override
  String get venueTabReport => '報表';

  @override
  String get venueNoSession => '請先開房間';

  @override
  String get codeStart => '開始發碼';

  @override
  String get codeStop => '停止發碼';

  @override
  String get codeHint => '一人一張。這張用掉後會自動換下一張。';

  @override
  String get codeReplace => '作廢並換一張';

  @override
  String get codeEntered => '已入場';

  @override
  String get codeReissue => '換手機重新發碼';

  @override
  String get codeReissueHint => '新手機入場後，舊手機會中斷。人數不變。';

  @override
  String get sessionNew => '開房間';

  @override
  String get sessionName => '房間名稱';

  @override
  String get sessionCapacity => '人數上限';

  @override
  String get sessionSides => '隊伍，以逗號分隔';

  @override
  String get sessionSidesDefault => '紅隊, 藍隊';

  @override
  String get sessionStart => '開始';

  @override
  String get sessionPause => '回到待命';

  @override
  String get sessionEnd => '結束房間';

  @override
  String get sessionEndConfirm => '所有人會中斷連線，未使用的入場碼失效，而且無法復原。';

  @override
  String get sessionOrganize => '以主辦方進入';

  @override
  String get sessionInRoom => '請先離開目前的房間';

  @override
  String get sessionEnded => '已結束';

  @override
  String get playerSplit => '建議分隊';

  @override
  String get playerSplitTitle => '建議分隊';

  @override
  String get playerSplitHint => '點玩家可以換隊。按下套用才會生效。';

  @override
  String get playerSplitNone => '所有人都已分隊';

  @override
  String get playerApply => '套用';

  @override
  String get playerRemove => '移出房間';

  @override
  String get playerRemoveConfirm => '玩家會中斷連線，要再入場需要新的入場碼。';

  @override
  String playerMove(String side) {
    return '換到 $side';
  }

  @override
  String get playerOffline => '離線';

  @override
  String get playerNone => '還沒有玩家';

  @override
  String get reportIssued => '發出';

  @override
  String get reportVoided => '作廢';

  @override
  String get reportWaiting => '未使用';

  @override
  String get reportHint => '發出 = 已入場 + 作廢 + 未使用';

  @override
  String get errLobbyServer => '請輸入有效的 https 位址';

  @override
  String get errLoginFailed => '帳號或密碼錯誤';

  @override
  String get errLoginTaken => '這個帳號已有人使用';

  @override
  String get errTooManyAttempts => '嘗試次數過多，請 15 分鐘後再試';

  @override
  String get errSignInAgain => '請重新登入';

  @override
  String get errVenueForbidden => '你沒有這項權限';

  @override
  String get errVenueInput => '請檢查填寫的內容';

  @override
  String get errVenueNotFound => '找不到';

  @override
  String get errVenueNotVerified => '場地尚未通過驗證';

  @override
  String get errTooManyRooms => '已達場地可同時開放的房間上限';

  @override
  String get errLastOwner => '場地至少要有一位業者';

  @override
  String get demoSession => '示範場';

  @override
  String get demoStart => '先試試示範場';

  @override
  String get demoHint => '這裡的隊友是模擬的，所有內容都不會離開這支手機。';

  @override
  String get demoLeaveConfirm => '示範場會關閉。';

  @override
  String get demoHello => '歡迎。長按訊息可以回覆或加上表情。';

  @override
  String get demoMarker => '集合點';

  @override
  String get demoMarkerPlaced => '我放了一個集合點，點提示可以在地圖上看到。';

  @override
  String get demoReply => '收到';

  @override
  String get errRoomKey => '加密金鑰不符，請向開場者索取新的連結';

  @override
  String get errSessionsOff => '這台伺服器沒有開放玩家自行開場';

  @override
  String get errServerBusy => '伺服器目前額滿，請稍後再試';

  @override
  String get errRateLimited => '操作太頻繁，請稍後再試';

  @override
  String get errTooLarge => '檔案太大，或場次的空間已用完';

  @override
  String get errNotAllowed => '只有開場者可以這樣做';

  @override
  String get errBadRequest => '請檢查輸入的內容後再試';

  @override
  String get errMemberGone => '這位成員已經離開';

  @override
  String get errRequestDenied => '開場者沒有同意，或申請已過期';

  @override
  String get errDemoMesh => '進入示範場前請先中斷 Mesh 電台';

  @override
  String get playJoin => '加入';

  @override
  String playJoinFrom(String server) {
    return '你受邀加入 $server 上的場次';
  }

  @override
  String get playPaste => '貼上邀請連結';

  @override
  String get playNew => '自己開場';

  @override
  String get playName => '場次名稱';

  @override
  String get playServer => '伺服器位址';

  @override
  String get playOpen => '開場';

  @override
  String get playOpening => '正在開場…';

  @override
  String get playPrivacy => '位置、訊息、照片與語音都在手機上加密，伺服器看不到內容。拿到邀請連結的人都能加入。';

  @override
  String get playLeaveConfirm => '這個場次的訊息與照片會從這支手機刪除，要回來需要邀請連結。';

  @override
  String get playAlreadyInside => '請先離開目前的房間，再重新開啟邀請連結。';

  @override
  String get playWaiting => '正在等開場者同意…';

  @override
  String get playStart => '開始';

  @override
  String get playPause => '暫停';

  @override
  String get playStandbyHint => '開始之前不會分享位置，現在可以先聊天。';

  @override
  String get playActiveHint => '所有人正在分享位置。';

  @override
  String get playInvite => '邀請';

  @override
  String get playInviteHint => '隊友掃描或點開連結就能加入，不需要帳號。';

  @override
  String get playShare => '分享';

  @override
  String playShareText(String link) {
    return '加入我的 NexTAK 場次：$link';
  }

  @override
  String get playCopy => '複製連結';

  @override
  String get playLinkCopied => '已複製連結';

  @override
  String get playNewLink => '換新邀請連結';

  @override
  String get playNewLinkConfirm => '舊的連結與 QR Code 會失效，已加入的人不受影響。';

  @override
  String get playPublic => '公開在大廳';

  @override
  String get playPublicHint => '登入大廳的玩家看得到名稱與人數，每個申請都要你同意。';

  @override
  String get playPublicSignIn => '請先登入同一台伺服器的大廳。';

  @override
  String get playPublicConfirm => '這個名稱會顯示給大廳裡的所有人，不會加密。';

  @override
  String get playPublicTitle => '公開名稱';

  @override
  String get playPublish => '公開';

  @override
  String get playHostOnly => '只有開場者能發言';

  @override
  String get playHostOnlyHint => '適用於所有聊天室，群組與私訊不受影響。';

  @override
  String get playEnd => '結束場次';

  @override
  String get playEndConfirm => '所有人會中斷連線，而且不能再重新開啟。';

  @override
  String playRequest(String name) {
    return '$name 想加入';
  }

  @override
  String get playAccept => '同意';

  @override
  String get playDeny => '拒絕';

  @override
  String playMembers(int count) {
    return '成員（$count）';
  }

  @override
  String get playYou => '你';

  @override
  String get playHost => '開場者';

  @override
  String get playOnline => '在線';

  @override
  String get playOffline => '離線';

  @override
  String get playKick => '移除';

  @override
  String playKickConfirm(String name) {
    return '$name 會被移除，該手機不能再加入，邀請連結也會換新。';
  }

  @override
  String get playHandOver => '交接為開場者';

  @override
  String playHandOverConfirm(String name) {
    return '$name 會成為開場者，你會變成一般成員。';
  }

  @override
  String get readyOk => '手機已準備好';

  @override
  String get readyTitle => '開始前請先處理';

  @override
  String get readyLocation => '尚未允許定位';

  @override
  String get readyPrecise => '只允許了大概位置';

  @override
  String get readyGps => '手機的定位功能已關閉';

  @override
  String get readyNotifications => '通知已關閉';

  @override
  String get readyBattery => '電池最佳化可能讓背景分享中斷';

  @override
  String get readyPowerSave => '省電模式已開啟';

  @override
  String get chatPhoto => '照片';

  @override
  String get chatVoice => '語音訊息';

  @override
  String get chatTakePhoto => '拍照';

  @override
  String get chatPickPhoto => '從相簿選擇';

  @override
  String get chatPhotoFailed => '無法傳送這張照片';

  @override
  String get chatMicDenied => '無法使用麥克風，請檢查權限';

  @override
  String get chatVoiceDiscard => '捨棄錄音';

  @override
  String get chatMediaFailed => '無法載入，點選重試';

  @override
  String chatNewMarker(String name) {
    return '新標記：$name';
  }

  @override
  String get chatRetry => '未送出，點選重試';

  @override
  String get chatPending => '傳送中';

  @override
  String get chatSent => '已送出';

  @override
  String get chatHostOnly => '目前只有開場者能在這裡發言';

  @override
  String get chatReply => '回覆';

  @override
  String get chatCopy => '複製';

  @override
  String get chatPin => '置頂';

  @override
  String get chatUnpin => '取消置頂';

  @override
  String get chatNewGroup => '建立群組';

  @override
  String get chatGroupName => '群組名稱';

  @override
  String get chatGroupCreate => '建立';

  @override
  String chatGroupSize(int count) {
    return '$count 位成員';
  }

  @override
  String unitBattery(int percent) {
    return '電量 $percent%';
  }

  @override
  String get rosterNoPosition => '尚無位置';

  @override
  String get lobbyPlayerSessions => '玩家自辦';

  @override
  String get lobbyRequestJoin => '申請加入';

  @override
  String get lobbyRequestJoinHint => '由開場者決定誰能加入，NexTAK 不驗證開場者的身分。';

  @override
  String alertJoinRequest(String name) {
    return '$name 想加入你的場次';
  }

  @override
  String get lobbyLeaveRoomFirst => '請先離開目前的房間';
}
