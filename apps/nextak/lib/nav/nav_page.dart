import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../map/geo.dart';
import 'nav_controller.dart';
import 'nav_errors.dart';
import 'nav_settings.dart';
import 'routing_data.dart';

/// 導航設定與離線道路資料管理。
class NavPage extends StatelessWidget {
  const NavPage({
    super.key,
    required this.nav,
    required this.data,
    required this.currentBounds,
  });

  final NavController nav;
  final RoutingDataController data;

  /// 目前地圖畫面範圍；地圖不可用時為 null。
  final Future<GeoBounds?> Function() currentBounds;

  String _size(int bytes) {
    if (bytes >= 1 << 20) return '${(bytes / (1 << 20)).toStringAsFixed(1)} MB';
    return '${(bytes / 1024).ceil()} KB';
  }

  Future<String?> _askName(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final ctl = TextEditingController(
      text: t.routingDefaultName(
        DateFormat.yMd(Localizations.localeOf(context).toString())
            .format(DateTime.now()),
      ),
    );
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.routingAreaName),
        content: TextField(controller: ctl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(c, ctl.text.trim()),
            child: Text(MaterialLocalizations.of(c).okButtonLabel),
          ),
        ],
      ),
    );
  }

  Future<void> _download(BuildContext context, {bool fromFile = false}) async {
    final b = await currentBounds();
    if (b == null || !context.mounted) return;
    String? file;
    if (fromFile) {
      final r = await FilePicker.pickFiles(type: FileType.any);
      file = r.firstOrNull?.path;
      if (file == null || !context.mounted) return;
    }
    final name = await _askName(context);
    if (name == null || name.isEmpty) return;
    if (file != null) {
      await data.importFile(name, b, file);
    } else {
      await data.download(name, b);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.navigation)),
      body: ListenableBuilder(
        listenable: Listenable.merge([nav, data]),
        builder: (context, _) {
          final s = nav.settings;
          final job = data.job;
          return ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.touch_app),
                title: Text(t.navLongPressHint),
              ),
              SwitchListTile(
                key: const Key('nav-share'),
                title: Text(t.navShareToggle),
                subtitle: Text(t.navShareHint),
                value: s.shareWithTeam,
                onChanged: (v) =>
                    nav.updateSettings(s.copyWith(shareWithTeam: v)),
              ),
              SwitchListTile(
                key: const Key('nav-autoremove'),
                title: Text(t.navAutoRemove),
                value: s.autoRemoveOnArrival,
                onChanged: (v) =>
                    nav.updateSettings(s.copyWith(autoRemoveOnArrival: v)),
              ),
              ListTile(
                title: Text(t.navArriveRadius),
                trailing: DropdownButton<int>(
                  key: const Key('nav-radius'),
                  value:
                      NavSettings.arriveRadiusChoices.contains(s.arriveRadiusM)
                      ? s.arriveRadiusM
                      : 50,
                  items: [
                    for (final m in NavSettings.arriveRadiusChoices)
                      DropdownMenuItem(
                        value: m,
                        child: Text(t.distanceMeters(m)),
                      ),
                  ],
                  onChanged: (v) =>
                      nav.updateSettings(s.copyWith(arriveRadiusM: v)),
                ),
              ),
              SwitchListTile(
                title: Text(t.navVoice),
                value: s.voice,
                onChanged: (v) => nav.updateSettings(s.copyWith(voice: v)),
              ),
              SwitchListTile(
                key: const Key('nav-offline-only'),
                title: Text(t.navOfflineOnly),
                subtitle: Text(t.navOfflineOnlyHint),
                value: s.source == RoutingSource.offlineOnly,
                onChanged: (v) => nav.updateSettings(
                  s.copyWith(
                    source: v ? RoutingSource.offlineOnly : RoutingSource.auto,
                  ),
                ),
              ),
              const Divider(),
              ListTile(
                title: Text(
                  t.routingData,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                subtitle: Text(t.routingDataHint),
              ),
              if (job != null)
                ListTile(
                  key: const Key('routing-job'),
                  title: Text(job.name),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(switch (job.phase) {
                        RoutingJobPhase.regionIndex => t.routingPhaseIndex,
                        RoutingJobPhase.download => t.routingPhaseDownload(
                          job.sourceName,
                        ),
                        RoutingJobPhase.ways => t.routingPhaseWays,
                        RoutingJobPhase.nodes => t.routingPhaseNodes,
                        RoutingJobPhase.build => t.routingPhaseBuild,
                      }),
                      const SizedBox(height: 4),
                      LinearProgressIndicator(value: job.fraction),
                      if (job.phase == RoutingJobPhase.download)
                        Text(
                          job.totalBytes == null
                              ? _size(job.receivedBytes)
                              : '${_size(job.receivedBytes)} / ${_size(job.totalBytes!)}',
                        ),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: t.cancel,
                    onPressed: data.cancel,
                  ),
                )
              else ...[
                ListTile(
                  key: const Key('routing-download'),
                  leading: const Icon(Icons.download),
                  title: Text(t.routingDownloadView),
                  subtitle: Text(t.routingDownloadNote),
                  onTap: () => _download(context),
                ),
                ListTile(
                  leading: const Icon(Icons.file_open),
                  title: Text(t.routingImportPbf),
                  subtitle: Text(t.routingImportPbfHint),
                  onTap: () => _download(context, fromFile: true),
                ),
              ],
              if (data.errorCode case final code?)
                ListTile(
                  key: const Key('routing-error'),
                  leading: const Icon(Icons.error_outline),
                  title: Text(routeErrorMessage(t, code)),
                ),
              if (data.areas.isEmpty)
                ListTile(title: Text(t.routingNoAreas))
              else
                for (final a in data.areas)
                  ListTile(
                    leading: const Icon(Icons.alt_route),
                    title: Text(a.name),
                    subtitle: Text(
                      t.routingAreaInfo(_size(a.sizeBytes), a.sourceName),
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      tooltip: t.delete,
                      onPressed: () async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (c) => AlertDialog(
                            content: Text(t.routingDeleteConfirm(a.name)),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(c, false),
                                child: Text(t.cancel),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(c, true),
                                child: Text(t.delete),
                              ),
                            ],
                          ),
                        );
                        if (ok == true) await data.delete(a);
                      },
                    ),
                  ),
            ],
          );
        },
      ),
    );
  }
}
