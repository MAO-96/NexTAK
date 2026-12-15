import '../l10n/app_localizations.dart';

/// 錯誤碼 → 在地化訊息（ADR-017：核心只回傳錯誤碼）。
String meshErrorMessage(AppLocalizations t, String code) => switch (code) {
  'MESH_NOT_READY' => t.errMeshNotReady,
  'MESH_CHANNEL_URL_INVALID' => t.errMeshChannelUrlInvalid,
  'MESH_NO_FREE_CHANNEL' => t.errMeshNoFreeChannel,
  'MESH_TOO_LARGE' => t.errMeshTooLarge,
  'MESH_UNSUPPORTED_PLATFORM' => t.meshUnsupported,
  'BLE_OFF' => t.errBleOff,
  'BLE_UNSUPPORTED' => t.errBleUnsupported,
  'BLE_PERMISSION_DENIED' => t.errBlePermissionDenied,
  'BLE_CONNECT_FAILED' => t.errBleConnectFailed,
  'BLE_CONNECTION_LOST' => t.errBleConnectionLost,
  'BLE_SCAN_FAILED' => t.errBleScanFailed,
  _ => t.errMeshGeneric(code),
};
