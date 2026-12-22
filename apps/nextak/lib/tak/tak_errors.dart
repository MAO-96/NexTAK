import '../l10n/app_localizations.dart';

/// 錯誤碼 → 在地化訊息（ADR-017：核心只回傳錯誤碼）。
String takErrorMessage(AppLocalizations t, String code) => switch (code) {
  'TAK_CONFIG_INVALID' => t.errTakConfigInvalid,
  'TAK_IN_ROOM' => t.errTakInRoom,
  'TAK_NO_CLIENT_CERT' => t.errTakNoClientCert,
  'TAK_NO_CA' => t.errTakNoCa,
  'TAK_PACKAGE_INVALID' => t.errTakPackageInvalid,
  'TAK_PACKAGE_NO_SERVER' => t.errTakPackageNoServer,
  'TLS_CLIENT_CERT_UNREADABLE' => t.errTlsClientCertUnreadable,
  'TLS_CLIENT_CERT_NO_KEY' => t.errTlsClientCertNoKey,
  'TLS_CA_UNREADABLE' => t.errTlsCaUnreadable,
  'TLS_CA_EMPTY' => t.errTlsCaEmpty,
  'TLS_SERVER_UNTRUSTED' => t.errTlsServerUntrusted,
  'TLS_SERVER_NAME_MISMATCH' => t.errTlsServerNameMismatch,
  'TLS_SERVER_CERT_EXPIRED' => t.errTlsServerCertExpired,
  'TLS_CLIENT_CERT_REJECTED' => t.errTlsClientCertRejected,
  'TLS_HANDSHAKE' => t.errTlsHandshake,
  'NET_RESOLVE' => t.errNetResolve,
  'NET_CONNECT' => t.errNetConnect,
  'NET_TIMEOUT' => t.errNetTimeout,
  'NET_CLOSED' => t.errNetClosed,
  'NET_IO' => t.errNetIo,
  _ => t.errTakGeneric(code),
};
