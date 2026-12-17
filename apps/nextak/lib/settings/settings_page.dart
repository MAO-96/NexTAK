import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/core_bridge.dart';
import '../l10n/app_localizations.dart';
import '../l10n/locale.dart';
import '../update/update_controller.dart';
import '../update/update_page.dart';
import '../ui/theme.dart';
import '../map/coords.dart';
import '../ui/display_settings.dart';
import 'credits_page.dart';
import 'dev_tools_page.dart';
import 'wipe.dart';
import 'wipe_page.dart';

/// 設定頁上的一個入口（連線、地圖等各功能的設定頁）。
class SettingsLink {
  const SettingsLink({
    required this.key,
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final Key key;
  final IconData icon;
  final String title;
  final VoidCallback onTap;
}

/// 設定頁（ADR-026）：所有設定集中在這裡，依「連線、地圖、介面語言、關於」分組；
/// 各功能的設定頁也能從主畫面直接進入。
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.locale,
    this.updates,
    this.coreVersion,
    this.core,
    this.mapCenter,
    this.links = const [],
    this.maps = const [],
    this.wiper,
    this.displaySettings,
    this.importedAttributions = const [],
  });

  /// 匯入圖源自帶的標示文字，顯示在「開源與資料來源」。
  final List<String> importedAttributions;

  final LocaleController locale;

  /// 連線類入口（TAK Server、Mesh 電台）。
  final List<SettingsLink> links;

  /// 地圖類入口（底圖、離線地圖、離線道路資料）。
  final List<SettingsLink> maps;

  /// Rust 核心；null 時不顯示開發者工具。
  final CoreBridge? core;
  final Future<(double, double)?> Function()? mapCenter;

  /// App 內更新；null 時不顯示「關於與更新」。
  final UpdateController? updates;
  final String? coreVersion;

  /// 清除本機資料；null 時不顯示。
  final DataWiper? wiper;

  /// 過期單位保留時間（ROADMAP 1.8）；null 時不顯示。
  final DisplaySettings? displaySettings;

  String _name(AppLocalizations t, Locale l) =>
      l.languageCode == 'zh' ? t.languageTraditionalChinese : t.languageEnglish;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.settings)),
      body: ListenableBuilder(
        listenable: locale,
        builder: (context, _) => ListView(
          children: [
            if (links.isNotEmpty) ...[
              _Header(t.settingsLinks),
              for (final l in links) _linkTile(l),
              const Divider(),
            ],
            if (maps.isNotEmpty) ...[
              _Header(t.settingsMap),
              for (final l in maps) _linkTile(l),
              if (displaySettings case final u?) ...[
                _keepStaleTile(t, u),
                _coordFormatTile(t, u),
                _nightModeTile(t, u),
              ],
              const Divider(),
            ],
            _Header(t.language),
            RadioGroup<AppLanguage>(
              groupValue: locale.language,
              onChanged: (v) {
                if (v != null) locale.setLanguage(v);
              },
              child: Column(
                children: [
                  for (final l in AppLanguage.values)
                    RadioListTile<AppLanguage>(
                      key: Key('language-${l.name}'),
                      value: l,
                      title: Text(switch (l) {
                        AppLanguage.system => t.languageSystemCurrent(
                          _name(
                            t,
                            resolveAppLocale(
                              WidgetsBinding
                                  .instance
                                  .platformDispatcher
                                  .locales,
                            ),
                          ),
                        ),
                        AppLanguage.english => t.languageEnglish,
                        AppLanguage.traditionalChinese =>
                          t.languageTraditionalChinese,
                      }),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                t.languageNote,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            if (updates case final u?) ...[
              const Divider(),
              ListenableBuilder(
                listenable: u,
                builder: (context, _) => ListTile(
                  key: const Key('open-about'),
                  leading: Badge(
                    isLabelVisible: u.hasUpdate,
                    smallSize: 8,
                    child: const Icon(Icons.info_outline),
                  ),
                  title: Text(t.aboutAndUpdates),
                  subtitle: Text(
                    u.hasUpdate
                        ? t.updateAvailableShort
                        : '${u.currentVersion ?? u.installed?.versionName ?? ''}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AboutUpdatePage(
                        controller: u,
                        coreVersion: coreVersion,
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const Divider(),
            ListTile(
              key: const Key('open-credits'),
              leading: const Icon(Icons.copyright_outlined),
              title: Text(t.creditsTitle),
              subtitle: Text(t.creditsSubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => CreditsPage(
                    importedAttributions: importedAttributions,
                    version: updates?.currentVersion?.toString(),
                  ),
                ),
              ),
            ),
            if (wiper case final w?) ...[
              const Divider(),
              ListTile(
                key: const Key('open-wipe'),
                leading: const Icon(
                  Icons.delete_forever,
                  color: NexTakColors.danger,
                ),
                title: Text(t.wipeTitle),
                subtitle: Text(t.wipeSubtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => WipePage(wiper: w)),
                ),
              ),
            ],
            if (core case final c?) ...[
              const Divider(),
              ListTile(
                key: const Key('open-devtools'),
                leading: const Icon(Icons.build_outlined),
                title: Text(t.devTools),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => DevToolsPage(core: c, center: mapCenter),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  static String _durationLabel(AppLocalizations t, Duration d) =>
      d.inMinutes == 0
      ? t.durationSeconds(d.inSeconds)
      : d.inHours >= 1
      ? t.durationHours(d.inHours)
      : t.durationMinutes(d.inMinutes);

  Widget _keepStaleTile(AppLocalizations t, DisplaySettings u) =>
      ListenableBuilder(
        listenable: u,
        builder: (context, _) => ListTile(
          leading: const Icon(Icons.blur_on),
          title: Text(t.keepStaleTitle),
          subtitle: Text(t.keepStaleHint),
          trailing: DropdownButton<Duration>(
            key: const Key('settings-keep-stale'),
            value: u.keepStale,
            onChanged: (d) {
              if (d != null) unawaited(u.setKeepStale(d));
            },
            items: [
              for (final d in DisplaySettings.choices)
                DropdownMenuItem(value: d, child: Text(_durationLabel(t, d))),
            ],
          ),
        ),
      );

  Widget _nightModeTile(AppLocalizations t, DisplaySettings u) =>
      ListenableBuilder(
        listenable: u,
        builder: (context, _) => SwitchListTile(
          key: const Key('settings-night-mode'),
          secondary: const Icon(Icons.nightlight_outlined),
          title: Text(t.nightMode),
          subtitle: Text(t.nightModeHint),
          value: u.nightMode,
          onChanged: (v) => unawaited(u.setNightMode(v)),
        ),
      );

  Widget _coordFormatTile(AppLocalizations t, DisplaySettings u) =>
      ListenableBuilder(
        listenable: u,
        builder: (context, _) => ListTile(
          leading: const Icon(Icons.my_location_outlined),
          title: Text(t.coordFormat),
          trailing: DropdownButton<CoordFormatDto>(
            key: const Key('settings-coord-format'),
            value: u.coordFormat,
            onChanged: (f) {
              if (f != null) unawaited(u.setCoordFormat(f));
            },
            items: [
              for (final f in CoordFormatDto.values)
                DropdownMenuItem(value: f, child: Text(coordFormatLabel(t, f))),
            ],
          ),
        ),
      );

  Widget _linkTile(SettingsLink l) => ListTile(
    key: l.key,
    leading: Icon(l.icon),
    title: Text(l.title),
    trailing: const Icon(Icons.chevron_right),
    onTap: l.onTap,
  );
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      child: Text(
        text,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
        ),
      ),
    );
  }
}
