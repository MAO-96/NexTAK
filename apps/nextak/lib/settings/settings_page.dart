import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../l10n/locale.dart';
import '../update/update_controller.dart';
import '../update/update_page.dart';

/// 設定頁：介面語言（ADR-017），以及關於與更新。
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    required this.locale,
    this.updates,
    this.coreVersion,
  });

  final LocaleController locale;

  /// App 內更新；null 時不顯示「關於與更新」。
  final UpdateController? updates;
  final String? coreVersion;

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
            ListTile(
              title: Text(
                t.language,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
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
          ],
        ),
      ),
    );
  }
}
