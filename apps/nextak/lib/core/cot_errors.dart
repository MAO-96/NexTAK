import '../l10n/app_localizations.dart';

/// 從核心錯誤（`錯誤碼: 英文說明`）取出錯誤碼；不是核心錯誤時回傳 null。
String? cotErrorCode(Object error) {
  final m = RegExp(r'(COT_[A-Z_]+):').firstMatch(error.toString());
  return m?.group(1);
}

/// 錯誤碼 → 在地化訊息（ADR-017：核心只回傳錯誤碼）。
String cotErrorMessage(AppLocalizations t, String code) => switch (code) {
  'COT_XML' => t.errCotXml,
  'COT_MISSING_EVENT' => t.errCotMissingEvent,
  'COT_MISSING_ATTRIBUTE' => t.errCotMissingAttribute,
  'COT_MISSING_POINT' => t.errCotMissingPoint,
  'COT_INVALID_VALUE' => t.errCotInvalidValue,
  _ => t.errCotGeneric(code),
};
