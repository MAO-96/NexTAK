import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_zxing/scanner.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'mesh_bridge.dart';
import 'mesh_controller.dart';
import 'mesh_errors.dart';
import 'mesh_link.dart';

/// Meshtastic 電台頁：連線、狀態、區域、加入與分享頻道、節點清單。
class MeshPage extends StatelessWidget {
  const MeshPage({super.key, required this.controller});

  final MeshController controller;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.meshRadio)),
      body: !controller.supported
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                t.meshUnsupported,
                key: const Key('mesh-unsupported'),
              ),
            )
          : ListenableBuilder(
              listenable: controller,
              builder: (context, _) => _MeshBody(controller: controller),
            ),
    );
  }
}

class _MeshBody extends StatelessWidget {
  const _MeshBody({required this.controller});

  final MeshController controller;

  String _status(AppLocalizations t) => switch (controller.status) {
    MeshStatus.idle => t.meshStatusIdle,
    MeshStatus.connecting => t.meshStatusConnecting,
    MeshStatus.handshaking => t.meshStatusHandshaking,
    MeshStatus.ready => t.meshStatusReady,
    MeshStatus.reconnecting => t.meshStatusReconnecting,
  };

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = controller;
    final r = c.radio;
    final saved = c.savedRadio;
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  saved?.name ?? t.meshRadio,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(_status(t), key: const Key('mesh-status')),
                if (r != null && r.ready) ...[
                  if (r.longName.isNotEmpty) Text(r.longName),
                  Text(t.meshFirmware(r.firmware)),
                  Text(t.meshTakVersion(r.takVersion)),
                  if (r.modemPreset.isNotEmpty)
                    Text(t.meshPreset(r.modemPreset)),
                  Text(
                    t.meshChannel(
                      r.primaryChannel.isEmpty
                          ? t.meshChannelDefault
                          : r.primaryChannel,
                    ),
                  ),
                  if (r.publicKey)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        t.meshPublicKeyWarning,
                        style: TextStyle(color: scheme.error),
                      ),
                    ),
                ],
                if (c.undecodable > 0) Text(t.meshUndecodable(c.undecodable)),
                if (c.errorCode case final code?)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      meshErrorMessage(t, code),
                      key: const Key('mesh-error'),
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('mesh-scan'),
                      onPressed: () => _ScanSheet.show(context, c),
                      icon: const Icon(Icons.bluetooth_searching),
                      label: Text(t.meshScan),
                    ),
                    if (c.connectedOrTrying)
                      OutlinedButton(
                        key: const Key('mesh-disconnect'),
                        onPressed: c.disconnect,
                        child: Text(t.meshDisconnect),
                      )
                    else if (saved != null)
                      OutlinedButton(
                        key: const Key('mesh-reconnect'),
                        onPressed: c.connectSaved,
                        child: Text(t.meshReconnect),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  t.meshOneClientHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        if (c.active && r != null) ...[
          _RegionCard(controller: c, radio: r),
          _RoleCard(controller: c, radio: r),
          Card(
            child: Column(
              children: [
                ListTile(
                  key: const Key('mesh-join'),
                  leading: const Icon(Icons.qr_code_scanner),
                  title: Text(t.meshJoinChannel),
                  onTap: () => _join(context, c),
                ),
                ListTile(
                  key: const Key('mesh-share'),
                  leading: const Icon(Icons.qr_code),
                  title: Text(t.meshShareChannel),
                  onTap: () => _share(context, c),
                ),
                ListTile(
                  key: const Key('mesh-set-name'),
                  leading: const Icon(Icons.badge),
                  title: Text(t.meshSetName),
                  onTap: () => _run(context, c.syncOwnerName),
                ),
              ],
            ),
          ),
        ],
        if (c.nodes.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(
              t.meshNodes(c.nodes.length),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final n in c.nodes)
            ListTile(
              dense: true,
              leading: Icon(n.takRole ? Icons.military_tech : Icons.router),
              title: Text(n.longName.isEmpty ? n.id : n.longName),
              subtitle: Text(
                [
                  n.id,
                  if (n.shortName.isNotEmpty) n.shortName,
                  if (n.hopsAway != null) t.meshHops(n.hopsAway!),
                  if (n.battery != null) '${n.battery}%',
                ].join(' · '),
              ),
            ),
        ],
      ],
    );
  }
}

Future<void> _run(BuildContext context, Future<void> Function() f) async {
  final t = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    await f();
    messenger.showSnackBar(SnackBar(content: Text(t.meshWritten)));
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(meshErrorMessage(t, meshErrorCode(e) ?? e.toString())),
      ),
    );
  }
}

String _roleLabel(AppLocalizations t, String role) => switch (role) {
  'CLIENT' => t.meshRoleClient,
  'CLIENT_MUTE' => t.meshRoleClientMute,
  'TAK' => t.meshRoleTak,
  'TAK_TRACKER' => t.meshRoleTakTracker,
  _ => role,
};

String _intervalLabel(AppLocalizations t, Duration d) => d.inSeconds < 60
    ? t.meshIntervalSeconds(d.inSeconds)
    : t.meshIntervalMinutes(d.inMinutes);

class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.controller, required this.radio});

  final MeshController controller;
  final MeshRadioDto radio;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final small = Theme.of(context).textTheme.bodySmall;
    final current = radio.deviceRole;
    final roles = [
      ...MeshController.deviceRoles,
      if (current.isNotEmpty && !MeshController.deviceRoles.contains(current))
        current,
    ];
    final intervals = [
      ...MeshController.reportIntervals,
      if (!MeshController.reportIntervals.contains(controller.reportInterval))
        controller.reportInterval,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownMenu<String>(
              key: const Key('mesh-role'),
              label: Text(t.meshDeviceRole),
              initialSelection: current.isEmpty ? null : current,
              dropdownMenuEntries: [
                for (final r in roles)
                  DropdownMenuEntry(value: r, label: _roleLabel(t, r)),
              ],
              onSelected: (r) {
                if (r != null && r != current) {
                  _run(context, () => controller.setDeviceRole(r));
                }
              },
            ),
            Text(t.meshRoleHint, style: small),
            const SizedBox(height: 12),
            DropdownMenu<Duration>(
              key: const Key('mesh-interval'),
              label: Text(t.meshReportInterval),
              initialSelection: controller.reportInterval,
              dropdownMenuEntries: [
                for (final d in intervals)
                  DropdownMenuEntry(value: d, label: _intervalLabel(t, d)),
              ],
              onSelected: (d) {
                if (d != null) unawaited(controller.setReportInterval(d));
              },
            ),
            Text(t.meshReportHint, style: small),
          ],
        ),
      ),
    );
  }
}

class _RegionCard extends StatelessWidget {
  const _RegionCard({required this.controller, required this.radio});

  final MeshController controller;
  final MeshRadioDto radio;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final unset = radio.region == 'UNSET';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownMenu<String>(
              key: const Key('mesh-region'),
              label: Text(t.meshRegion),
              initialSelection: unset ? null : radio.region,
              dropdownMenuEntries: [
                for (final r in controller.regions)
                  DropdownMenuEntry(value: r, label: r),
              ],
              onSelected: (r) {
                if (r != null && r != radio.region) {
                  _run(context, () => controller.setRegion(r));
                }
              },
            ),
            if (unset)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  t.meshRegionUnset,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Text(
              t.meshRegionHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// 搜尋並選擇電台。
class _ScanSheet extends StatefulWidget {
  const _ScanSheet({required this.controller});

  final MeshController controller;

  static Future<void> show(BuildContext context, MeshController c) =>
      showModalBottomSheet<void>(
        context: context,
        builder: (_) => _ScanSheet(controller: c),
      );

  @override
  State<_ScanSheet> createState() => _ScanSheetState();
}

class _ScanSheetState extends State<_ScanSheet> {
  final _found = <String, MeshRadioDevice>{};
  StreamSubscription<MeshRadioDevice>? _sub;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sub = widget.controller.scan().listen(
      (d) => setState(() => _found[d.id] = d),
      onError: (Object e) =>
          setState(() => _error = meshErrorCode(e) ?? 'BLE_SCAN_FAILED'),
    );
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(t.meshScanning),
            trailing: _error == null
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : null,
          ),
          if (_error case final e?)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(meshErrorMessage(t, e)),
            )
          else if (_found.isEmpty)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(t.meshNoRadios),
            ),
          for (final d in _found.values)
            ListTile(
              leading: const Icon(Icons.cell_tower),
              title: Text(d.name),
              subtitle: Text(d.rssi == null ? d.id : '${d.id} · ${d.rssi} dBm'),
              trailing: Text(t.meshConnect),
              onTap: () {
                Navigator.of(context).pop();
                unawaited(widget.controller.connect(d));
              },
            ),
        ],
      ),
    );
  }
}

/// 取得頻道網址：掃 QR、從圖片讀取或貼上，確認後寫入電台。
Future<void> _join(BuildContext context, MeshController c) async {
  final t = AppLocalizations.of(context);
  final source = await showModalBottomSheet<int>(
    context: context,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.qr_code_scanner),
            title: Text(t.meshScanQr),
            onTap: () => Navigator.pop(ctx, 0),
          ),
          ListTile(
            leading: const Icon(Icons.image),
            title: Text(t.meshQrFromImage),
            onTap: () => Navigator.pop(ctx, 1),
          ),
          ListTile(
            key: const Key('mesh-paste'),
            leading: const Icon(Icons.link),
            title: Text(t.meshPasteUrl),
            onTap: () => Navigator.pop(ctx, 2),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return;
  String? url;
  switch (source) {
    case 0:
      url = (await scanBarcode(context, formats: {BarcodeFormat.qrCode}))?.text;
    case 1:
      final picked = await FilePicker.pickFiles(type: FileType.image);
      if (picked.isEmpty) return;
      final bytes = BytesBuilder(copy: false);
      await picked.first.readAsByteStream().forEach(bytes.add);
      final code = await const BarcodeReader(formats: {BarcodeFormat.qrCode})
          .read(bytes.takeBytes());
      url = code?.text;
      if (url == null && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(t.meshNoQr)));
        return;
      }
    default:
      if (!context.mounted) return;
      url = await _askUrl(context);
  }
  if (url == null || url.trim().isEmpty || !context.mounted) return;
  final MeshChannelUrlDto parsed;
  try {
    parsed = c.parseChannelUrl(url);
  } catch (e) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          meshErrorMessage(t, meshErrorCode(e) ?? 'MESH_CHANNEL_URL_INVALID'),
        ),
      ),
    );
    return;
  }
  final add = await _confirmJoin(context, parsed);
  if (add == null || !context.mounted) return;
  await _run(context, () => c.joinChannel(url!, add: add));
}

Future<String?> _askUrl(BuildContext context) async {
  final t = AppLocalizations.of(context);
  final text = TextEditingController();
  final clip = await Clipboard.getData(Clipboard.kTextPlain);
  if (clip?.text?.contains('meshtastic.org/e') == true) text.text = clip!.text!;
  if (!context.mounted) return null;
  final r = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.meshPasteUrl),
      content: TextField(
        key: const Key('mesh-url'),
        controller: text,
        decoration: const InputDecoration(
          hintText: 'https://meshtastic.org/e/#...',
        ),
        maxLines: 3,
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
        FilledButton(
          key: const Key('mesh-url-ok'),
          onPressed: () => Navigator.pop(ctx, text.text),
          child: Text(t.meshJoinChannel),
        ),
      ],
    ),
  );
  text.dispose();
  return r;
}

/// 顯示頻道內容並讓使用者選擇取代或加入。回傳 `add`，取消時為 null。
Future<bool?> _confirmJoin(BuildContext context, MeshChannelUrlDto u) {
  final t = AppLocalizations.of(context);
  final error = TextStyle(color: Theme.of(context).colorScheme.error);
  return showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.meshJoinConfirmTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final ch in u.channels)
            Text(
              t.meshChannel(ch.name.isEmpty ? t.meshChannelDefault : ch.name),
            ),
          if (u.region != null || u.modemPreset != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                t.meshJoinLoraWarning(u.region ?? '-', u.modemPreset ?? '-'),
              ),
            ),
          if (u.channels.any((c) => c.publicKey))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(t.meshPublicKeyWarning, style: error),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t.cancel)),
        TextButton(
          key: const Key('mesh-join-add'),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(t.meshJoinAdd),
        ),
        FilledButton(
          key: const Key('mesh-join-replace'),
          onPressed: () => Navigator.pop(ctx, false),
          child: Text(t.meshJoinReplace),
        ),
      ],
    ),
  );
}

Future<void> _share(BuildContext context, MeshController c) async {
  final t = AppLocalizations.of(context);
  final url = c.channelUrl;
  if (url == null) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.meshShareChannel),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(8),
            child: BarcodeView(url, width: 240, height: 240),
          ),
          const SizedBox(height: 8),
          Text(t.meshShareHint, style: Theme.of(ctx).textTheme.bodySmall),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: url));
            if (ctx.mounted) {
              ScaffoldMessenger.of(ctx)
                  .showSnackBar(SnackBar(content: Text(t.meshCopied)));
            }
          },
          child: Text(t.meshCopy),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
        ),
      ],
    ),
  );
}
