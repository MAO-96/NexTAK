import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../background/link_service.dart';
import '../l10n/app_localizations.dart';
import 'location_source.dart';
import 'tak_bridge.dart';
import 'tak_controller.dart';
import 'tak_errors.dart';
import 'tak_settings.dart';
import 'team.dart';

/// 選到的檔案。
class PickedFile {
  const PickedFile(this.name, this.bytes);
  final String name;
  final Uint8List bytes;
}

/// 檔案選擇（測試可替換）。
typedef FilePick = Future<PickedFile?> Function();

Future<PickedFile?> systemFilePick() async {
  // Android 的檔案選擇器不認得 .p12、.zip 以外的部分 MIME，改用 any 再由內容判斷。
  final picked = await FilePicker.pickFiles(type: FileType.any);
  if (picked.isEmpty) return null;
  final f = picked.first;
  final builder = BytesBuilder(copy: false);
  await for (final chunk in f.readAsByteStream()) {
    builder.add(chunk);
  }
  return PickedFile(f.name, builder.takeBytes());
}

/// TAK Server 設定：輸入伺服器資訊、匯入資料包或憑證、連線與中斷。
class TakServerPage extends StatefulWidget {
  const TakServerPage({
    super.key,
    required this.controller,
    this.pickFile = systemFilePick,
  });

  final TakController controller;
  final FilePick pickFile;

  @override
  State<TakServerPage> createState() => _TakServerPageState();
}

class _TakServerPageState extends State<TakServerPage> {
  late final TextEditingController _host;
  late final TextEditingController _port;
  late final TextEditingController _callsign;
  late bool _tls;
  late bool _verifyHostname;
  late String _team;
  late String _role;
  bool _busy = false;

  TakController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    final s = _c.settings;
    _host = TextEditingController(text: s?.host ?? '');
    _port = TextEditingController(
      text: '${s?.port ?? TakServerSettings.defaultPort}',
    );
    _callsign = TextEditingController(text: s?.callsign ?? '');
    _tls = s?.tls ?? true;
    _verifyHostname = s?.verifyHostname ?? false;
    _team = s?.team ?? defaultTeam;
    _role = s?.role ?? defaultRole;
  }

  @override
  void dispose() {
    _host.dispose();
    _port.dispose();
    _callsign.dispose();
    super.dispose();
  }

  TakServerSettings _current() => TakServerSettings(
    host: _host.text.trim(),
    port: int.tryParse(_port.text.trim()) ?? 0,
    tls: _tls,
    verifyHostname: _verifyHostname,
    callsign: _callsign.text.trim(),
    team: _team,
    role: _role,
    description: _c.settings?.description,
  );

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<String?> _askPassword(String name) {
    final t = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.takPasswordFor(name)),
        content: TextField(
          key: const Key('tak-password'),
          controller: ctrl,
          obscureText: true,
          autofocus: true,
          decoration: InputDecoration(labelText: t.takPassword),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('tak-password-ok'),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: Text(t.ok),
          ),
        ],
      ),
    );
  }

  /// 以給定密碼匯入；密碼錯誤時詢問使用者後重試。
  Future<bool> _importWithPassword(
    String name,
    String? password,
    Future<void> Function(String password) doImport,
  ) async {
    var pw = password;
    while (true) {
      if (pw == null) {
        pw = await _askPassword(name);
        if (pw == null || !mounted) return false;
      }
      try {
        await doImport(pw);
        return true;
      } catch (e) {
        final code = takErrorCode(e) ?? 'TAK_UNKNOWN';
        if (!mounted) return false;
        final wrongPassword =
            code == 'TLS_CLIENT_CERT_UNREADABLE' || code == 'TLS_CA_UNREADABLE';
        _snack(takErrorMessage(AppLocalizations.of(context), code));
        if (!wrongPassword) return false;
        pw = null;
      }
    }
  }

  Future<void> _run(Future<void> Function() body) async {
    setState(() => _busy = true);
    try {
      await body();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importPackage() => _run(() async {
    final t = AppLocalizations.of(context);
    final f = await widget.pickFile();
    if (f == null || !mounted) return;
    final tmp = await Directory.systemTemp.createTemp('nextak-tak');
    try {
      final path = '${tmp.path}/package.zip';
      await File(path).writeAsBytes(f.bytes);
      final TakPackageDto p;
      try {
        p = await _c.readPackage(path);
      } catch (e) {
        if (mounted) {
          _snack(takErrorMessage(t, takErrorCode(e) ?? 'TAK_PACKAGE_INVALID'));
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        if (p.host != null) _host.text = p.host!;
        if (p.port != null) _port.text = '${p.port}';
        if (p.protocol != null) _tls = p.protocol != 'tcp';
      });
      if (p.protocol == 'quic') _snack(t.takQuicUnsupported);
      final ca = p.ca;
      if (ca != null) {
        await _importWithPassword(
          f.name,
          p.caPassword,
          (pw) => _c.importCa(ca, pw),
        );
      }
      final cert = p.clientCert;
      if (cert != null) {
        await _importWithPassword(
          f.name,
          p.clientPassword,
          (pw) => _c.importClientCert(cert, pw),
        );
      } else if (p.needsEnrollment && mounted) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(t.takNeedsEnrollment),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(t.ok),
              ),
            ],
          ),
        );
      }
      await _c.saveSettings(
        TakServerSettings(
          host: _host.text.trim(),
          port: int.tryParse(_port.text.trim()) ?? 0,
          tls: _tls,
          verifyHostname: _verifyHostname,
          callsign: _callsign.text.trim(),
          team: _team,
          role: _role,
          description: p.description,
        ),
      );
      if (mounted) _snack(t.takPackageImported);
    } finally {
      await tmp.delete(recursive: true);
    }
  });

  Future<void> _importClientCert() => _run(() async {
    final f = await widget.pickFile();
    if (f == null || !mounted) return;
    await _importWithPassword(
      f.name,
      null,
      (pw) => _c.importClientCert(f.bytes, pw),
    );
  });

  Future<void> _importCa() => _run(() async {
    final f = await widget.pickFile();
    if (f == null || !mounted) return;
    // PEM 不需要密碼。
    final isPem = String.fromCharCodes(f.bytes.take(64))
        .trimLeft()
        .startsWith('-----BEGIN');
    await _importWithPassword(
      f.name,
      isPem ? '' : null,
      (pw) => _c.importCa(f.bytes, pw),
    );
  });

  Future<void> _connect() => _run(() async {
    await _c.saveSettings(_current());
    await _c.connect();
  });

  Future<void> _disconnect() => _run(_c.disconnect);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.takServer)),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final locked = _c.active || _busy;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _StatusCard(controller: _c),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('tak-import-package'),
                onPressed: locked ? null : _importPackage,
                icon: const Icon(Icons.folder_zip),
                label: Text(t.takImportPackage),
              ),
              const SizedBox(height: 16),
              TextField(
                key: const Key('tak-host'),
                controller: _host,
                enabled: !locked,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: t.takHost,
                  hintText: 'tak.example.com',
                ),
              ),
              TextField(
                key: const Key('tak-port'),
                controller: _port,
                enabled: !locked,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: t.takPort),
              ),
              TextField(
                key: const Key('tak-callsign'),
                controller: _callsign,
                enabled: !locked,
                autocorrect: false,
                decoration: InputDecoration(labelText: t.takCallsign),
              ),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: const Key('tak-team'),
                      initialValue: _team,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: t.takTeam),
                      items: [
                        for (final team in teamColors)
                          DropdownMenuItem(
                            value: team,
                            child: Row(
                              children: [
                                _TeamDot(team: team),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    teamColorLabel(t, team),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      onChanged: locked
                          ? null
                          : (v) => setState(() => _team = v ?? _team),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: const Key('tak-role'),
                      initialValue: _role,
                      isExpanded: true,
                      decoration: InputDecoration(labelText: t.takRole),
                      items: [
                        for (final role in teamRoles)
                          DropdownMenuItem(
                            value: role,
                            child: Text(
                              teamRoleLabel(t, role),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: locked
                          ? null
                          : (v) => setState(() => _role = v ?? _role),
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  t.takTeamHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              SwitchListTile(
                key: const Key('tak-tls'),
                contentPadding: EdgeInsets.zero,
                title: Text(t.takUseTls),
                subtitle: _tls ? null : Text(t.takPlainWarning),
                value: _tls,
                onChanged: locked ? null : (v) => setState(() => _tls = v),
              ),
              if (_tls) ...[
                SwitchListTile(
                  key: const Key('tak-verify-hostname'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(t.takVerifyHostname),
                  subtitle: Text(t.takVerifyHostnameHint),
                  value: _verifyHostname,
                  onChanged: locked
                      ? null
                      : (v) => setState(() => _verifyHostname = v),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _c.clientSubject == null
                        ? Icons.badge_outlined
                        : Icons.badge,
                  ),
                  title: Text(
                    _c.clientSubject == null
                        ? t.takClientCertMissing
                        : t.takClientCertOk(_c.clientSubject!),
                    key: const Key('tak-client-cert-status'),
                  ),
                  trailing: IconButton(
                    key: const Key('tak-import-client-cert'),
                    tooltip: t.takImportClientCert,
                    icon: const Icon(Icons.upload_file),
                    onPressed: locked ? null : _importClientCert,
                  ),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _c.caCount == null
                        ? Icons.verified_user_outlined
                        : Icons.verified_user,
                  ),
                  title: Text(
                    _c.caCount == null
                        ? t.takCaMissing
                        : t.takCaOk(_c.caCount!),
                    key: const Key('tak-ca-status'),
                  ),
                  trailing: IconButton(
                    key: const Key('tak-import-ca'),
                    tooltip: t.takImportCa,
                    icon: const Icon(Icons.upload_file),
                    onPressed: locked ? null : _importCa,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (_c.active)
                FilledButton.tonalIcon(
                  key: const Key('tak-disconnect'),
                  onPressed: _busy ? null : _disconnect,
                  icon: const Icon(Icons.link_off),
                  label: Text(t.takDisconnect),
                )
              else
                FilledButton.icon(
                  key: const Key('tak-connect'),
                  onPressed: _busy ? null : _connect,
                  icon: const Icon(Icons.link),
                  label: Text(t.takConnect),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.controller});

  final TakController controller;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = controller;
    final (icon, color, text) = switch (c.status) {
      TakStatus.idle => (Icons.cloud_off, Colors.grey, t.takStatusIdle),
      TakStatus.connecting => (
        Icons.cloud_sync,
        Colors.amber,
        t.takStatusConnecting,
      ),
      TakStatus.connected => (
        Icons.cloud_done,
        Colors.green,
        t.takStatusConnected,
      ),
      TakStatus.retrying => (
        Icons.cloud_sync,
        Colors.orange,
        t.takStatusRetrying,
      ),
    };
    final lines = <String>[
      if (c.errorCode != null) takErrorMessage(t, c.errorCode!),
      if (c.serverVersion != null && c.status == TakStatus.connected)
        t.takServerVersion(c.serverVersion!),
      if (c.status == TakStatus.connected) t.takUnitsOnMap(c.units.length),
      if (c.active && c.locationAccess == LocationAccess.denied)
        t.takLocationDenied,
      if (c.active && c.locationAccess == LocationAccess.serviceOff)
        t.takLocationOff,
      if (c.active)
        backgroundSupported ? t.takBackgroundOn : t.takForegroundOnly,
    ];
    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(text, key: const Key('tak-status')),
        subtitle: lines.isEmpty
            ? null
            : Text(lines.join('\n'), key: const Key('tak-status-detail')),
      ),
    );
  }
}

/// 隊伍顏色的小圓點。
class _TeamDot extends StatelessWidget {
  const _TeamDot({required this.team});

  final String team;

  @override
  Widget build(BuildContext context) {
    final hex = teamColorHex(team) ?? '#00BCD4';
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: Color(int.parse('FF${hex.substring(1)}', radix: 16)),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.black54),
      ),
    );
  }
}
