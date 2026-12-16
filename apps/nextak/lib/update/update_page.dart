import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'release_info.dart';
import 'update_controller.dart';

/// 錯誤碼 → 介面文字（ADR-017）。
String updateErrorText(AppLocalizations t, UpdateController c) =>
    switch (c.error) {
      null => '',
      UpdateError.network => t.updErrNetwork,
      UpdateError.noRelease => t.updErrNoRelease,
      UpdateError.noCompatibleBuild => t.updErrNoCompatibleBuild(
        '${c.latest?.version ?? ''}',
      ),
      UpdateError.noChecksum => t.updErrNoChecksum,
      UpdateError.download => t.updErrDownload,
      UpdateError.hashMismatch => t.updErrHashMismatch,
      UpdateError.notApk => t.updErrNotApk,
      UpdateError.wrongPackage => t.updErrWrongPackage,
      UpdateError.notNewer => t.updErrNotNewer,
      UpdateError.signatureMismatch => t.updErrSignatureMismatch(
        releasesPageUrl,
      ),
      UpdateError.installFailed => t.updErrInstallFailed,
    };

/// 啟動時發現新版的提示。按「下載並安裝」後進入關於與更新頁顯示進度。
Future<void> showUpdatePrompt(BuildContext context, UpdateController c) async {
  final latest = c.latest;
  if (latest == null) return;
  final t = AppLocalizations.of(context);
  final go = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.updAvailableTitle),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t.updAvailable(
                '${latest.version}',
                '${c.currentVersion ?? c.installed?.versionName ?? ''}',
              ),
            ),
            if (latest.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                _trimNotes(latest.notes),
                style: Theme.of(ctx).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const Key('update-later'),
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(t.updLater),
        ),
        FilledButton(
          key: const Key('update-go'),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(t.updDownloadInstall),
        ),
      ],
    ),
  );
  if (go != true || !context.mounted) return;
  // 不等待：進度在關於與更新頁顯示。
  c.downloadAndInstall();
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => AboutUpdatePage(controller: c)),
  );
}

/// 重新下載可能解決的錯誤；其他錯誤改為重新檢查。
const _retryDownload = {
  UpdateError.download,
  UpdateError.hashMismatch,
  UpdateError.notApk,
  UpdateError.installFailed,
};

String _trimNotes(String notes) {
  final s = notes.trim();
  return s.length > 1200 ? '${s.substring(0, 1200)}…' : s;
}

/// 關於與更新：版本、手動檢查、自動檢查開關、下載進度、授權頁。
class AboutUpdatePage extends StatelessWidget {
  const AboutUpdatePage({
    super.key,
    required this.controller,
    this.coreVersion,
  });

  final UpdateController controller;

  /// Rust 核心版本（顯示用）。
  final String? coreVersion;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.aboutAndUpdates)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final c = controller;
          final version = c.installed?.versionName;
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(
                  version == null || version.isEmpty
                      ? t.updVersionUnknown
                      : t.updVersion(version),
                  key: const Key('update-current-version'),
                ),
                subtitle: coreVersion == null ? null : Text(coreVersion!),
              ),
              if (!c.supported)
                ListTile(
                  leading: const Icon(Icons.system_update_alt),
                  title: Text(t.updUnsupported(releasesPageUrl)),
                )
              else ...[
                _StatusTile(controller: c),
                SwitchListTile(
                  key: const Key('update-auto-check'),
                  title: Text(t.updAutoCheck),
                  subtitle: Text(t.updAutoCheckHint),
                  value: c.autoCheck,
                  onChanged: c.setAutoCheck,
                ),
                if (c.latest case final latest?
                    when c.hasUpdate && latest.notes.trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          t.updReleaseNotes,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        SelectableText(_trimNotes(latest.notes)),
                      ],
                    ),
                  ),
              ],
              const Divider(),
              ListTile(
                leading: const Icon(Icons.code),
                title: SelectableText(t.updSource(releasesPageUrl)),
              ),
              ListTile(
                leading: const Icon(Icons.gavel),
                title: Text(t.updLicenses),
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: t.appTitle,
                  applicationVersion: version,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StatusTile extends StatelessWidget {
  const _StatusTile({required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = controller;
    final latest = c.latest;
    final checked = c.lastChecked;
    final checkedText = checked == null
        ? null
        : t.updLastChecked(
            '${MaterialLocalizations.of(context).formatShortDate(checked)} '
            '${TimeOfDay.fromDateTime(checked).format(context)}',
          );
    final check = OutlinedButton(
      key: const Key('update-check'),
      onPressed: c.check,
      child: Text(t.updCheckNow),
    );
    final (String title, Widget? trailing, Widget? below) = switch (c.phase) {
      UpdatePhase.idle => (t.updCheckNow, check, null),
      UpdatePhase.checking => (
        t.updChecking,
        const SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        null,
      ),
      UpdatePhase.upToDate => (t.updUpToDate, check, null),
      UpdatePhase.available => (
        t.updAvailable(
          '${latest?.version}',
          '${c.currentVersion ?? c.installed?.versionName}',
        ),
        FilledButton(
          key: const Key('update-download'),
          onPressed: c.downloadAndInstall,
          child: Text(t.updDownloadInstall),
        ),
        null,
      ),
      UpdatePhase.downloading => (
        c.progress == null
            ? t.updDownloadingUnknown
            : t.updDownloading('${(c.progress! * 100).floor()}'),
        null,
        LinearProgressIndicator(value: c.progress),
      ),
      UpdatePhase.downloaded => (
        c.needsPermission
            ? t.updNeedsPermission
            : t.updAvailable(
                '${latest?.version}',
                '${c.currentVersion ?? c.installed?.versionName}',
              ),
        FilledButton(
          key: const Key('update-install'),
          onPressed: c.install,
          child: Text(t.updInstall),
        ),
        null,
      ),
      UpdatePhase.installing => (
        t.updInstalling,
        OutlinedButton(
          key: const Key('update-install'),
          onPressed: c.install,
          child: Text(t.updInstall),
        ),
        null,
      ),
      UpdatePhase.error => (
        updateErrorText(t, c),
        // 有新版資訊時重試下載，否則重新檢查。
        latest != null && _retryDownload.contains(c.error)
            ? FilledButton(
                key: const Key('update-download'),
                onPressed: c.downloadAndInstall,
                child: Text(t.updDownloadInstall),
              )
            : check,
        null,
      ),
    };
    return ListTile(
      leading: Icon(
        c.hasUpdate ? Icons.system_update : Icons.system_update_alt,
        color: c.phase == UpdatePhase.error
            ? Theme.of(context).colorScheme.error
            : null,
      ),
      title: Text(title, key: const Key('update-status')),
      subtitle: below != null || checkedText != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (below != null) ...[const SizedBox(height: 6), below],
                if (checkedText != null) Text(checkedText),
              ],
            )
          : null,
      trailing: trailing,
      isThreeLine: below != null && checkedText != null,
    );
  }
}
