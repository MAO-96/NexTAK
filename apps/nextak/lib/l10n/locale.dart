import 'package:flutter/widgets.dart';

/// 介面語言規則（ADR-017）：系統為繁體中文（zh-Hant，或 zh-TW／HK／MO）時用繁中，其他一律英文。
/// App 內切換語言的設定頁在 ROADMAP 0.12 實作。
const supportedAppLocales = [
  Locale('en'),
  Locale.fromSubtags(languageCode: 'zh', scriptCode: 'Hant'),
];

Locale resolveAppLocale(List<Locale>? deviceLocales) {
  for (final l in deviceLocales ?? const <Locale>[]) {
    if (l.languageCode == 'zh' &&
        (l.scriptCode == 'Hant' ||
            const {'TW', 'HK', 'MO'}.contains(l.countryCode))) {
      return supportedAppLocales[1];
    }
    if (l.languageCode == 'en') return supportedAppLocales[0];
  }
  return supportedAppLocales[0];
}
