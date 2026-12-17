import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'app_localizations.dart';

/// 介面語言規則（ADR-017）：預設跟隨系統；系統為繁體中文（zh-Hant，或 zh-TW／HK／MO）時用繁中，
/// 其他一律英文。使用者可在設定頁改成固定英文或繁體中文，即時切換。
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

/// 使用者選的介面語言。
enum AppLanguage {
  /// 跟隨系統語言（預設）。
  system,
  english,
  traditionalChinese;

  /// 固定語言時的 Locale；跟隨系統時為 null。
  Locale? get fixedLocale => switch (this) {
    system => null,
    english => supportedAppLocales[0],
    traditionalChinese => supportedAppLocales[1],
  };
}

/// 介面語言設定（存在 App 私有資料夾的 `ui/settings.json`）。
///
/// UI 以外的地方（導航語音、背景服務通知）用 [strings] 取得目前語言的字串。
class LocaleController extends ChangeNotifier {
  LocaleController({this.rootDir, List<Locale> Function()? deviceLocales})
    : _deviceLocales =
          deviceLocales ?? (() => PlatformDispatcher.instance.locales);

  /// 設定檔所在資料夾；null 時不存檔（測試用）。
  final Directory? rootDir;
  final List<Locale> Function() _deviceLocales;

  AppLanguage _language = AppLanguage.system;

  AppLanguage get language => _language;

  /// 給 MaterialApp.locale：跟隨系統時為 null，交給 localeListResolutionCallback。
  Locale? get fixedLocale => _language.fixedLocale;

  /// 目前實際使用的語言。
  Locale get effectiveLocale =>
      _language.fixedLocale ?? resolveAppLocale(_deviceLocales());

  /// 目前語言的字串（不需要 BuildContext）。
  AppLocalizations strings() => lookupAppLocalizations(effectiveLocale);

  File? get _file =>
      rootDir == null ? null : File('${rootDir!.path}/settings.json');

  Future<void> init() async {
    final f = _file;
    if (f == null || !await f.exists()) return;
    try {
      final json = jsonDecode(await f.readAsString());
      final name = json is Map ? json['language'] : null;
      _language = AppLanguage.values.firstWhere(
        (l) => l.name == name,
        orElse: () => AppLanguage.system,
      );
    } on FormatException {
      _language = AppLanguage.system;
    }
  }

  Future<void> setLanguage(AppLanguage language) async {
    if (language == _language) return;
    _language = language;
    notifyListeners();
    final f = _file;
    if (f == null) return;
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode({'language': language.name}));
  }
}
