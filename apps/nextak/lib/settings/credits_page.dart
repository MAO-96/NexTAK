import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// 一筆資料來源：名稱、授權與用途。名稱與授權是專有名詞，不翻譯。
typedef DataCredit = ({
  String name,
  String license,
  String Function(AppLocalizations) usage,
});

/// App 內建使用的資料來源。新增來源時加在這裡，並同步 NOTICE.md 與 docs/SETUP.md §6。
final builtInCredits = <DataCredit>[
  (
    name: 'OpenStreetMap',
    license: '© OpenStreetMap contributors · ODbL',
    usage: (t) => t.creditUsageOsm,
  ),
  (
    name: 'OpenFreeMap · OpenMapTiles',
    license: '© OpenFreeMap © OpenMapTiles',
    usage: (t) => t.creditUsageBasemap,
  ),
  (
    name: 'FOSSGIS routing service (OSRM)',
    license: 'routing.openstreetmap.de',
    usage: (t) => t.creditUsageRouting,
  ),
  (
    name: 'Geofabrik',
    license: 'download.geofabrik.de · ODbL',
    usage: (t) => t.creditUsageRoadData,
  ),
  (
    name: 'Terrain Tiles on AWS',
    license:
        'USGS SRTM / 3DEP, GMTED2010, ETOPO1, Copernicus EU-DEM and others',
    usage: (t) => t.creditUsageTerrain,
  ),
];

/// 「設定 → 開源與資料來源」：App 用到的所有資料來源與開源授權集中在這一頁
/// （地圖上只留引擎內建的小 ⓘ，其他畫面不再重複標示）。
class CreditsPage extends StatelessWidget {
  const CreditsPage({
    super.key,
    this.importedAttributions = const [],
    this.version,
  });

  /// 使用者匯入的圖源自帶的標示文字（去重後顯示）。
  final List<String> importedAttributions;
  final String? version;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final imported = importedAttributions
        .map((a) => a.trim())
        .where((a) => a.isNotEmpty)
        .toSet()
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text(t.creditsTitle)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(t.creditsIntro, style: small),
          ),
          for (final c in builtInCredits)
            ListTile(
              title: Text(c.name),
              subtitle: Text('${c.usage(t)}\n${c.license}'),
              isThreeLine: true,
            ),
          if (imported.isNotEmpty) ...[
            const Divider(),
            ListTile(
              title: Text(t.creditsImported),
              subtitle: Text(imported.join('\n')),
            ),
          ],
          const Divider(),
          ListTile(
            key: const Key('open-licenses'),
            leading: const Icon(Icons.gavel),
            title: Text(t.updLicenses),
            subtitle: Text(t.creditsLicensesHint),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showLicensePage(
              context: context,
              applicationName: t.appTitle,
              applicationVersion: version,
            ),
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
