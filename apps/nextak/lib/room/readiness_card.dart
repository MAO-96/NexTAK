import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../tak/location_source.dart';
import '../ui/theme.dart';
import 'device_status.dart';

/// 加入前檢查：只列出需要處理的項目，點選直接開啟對應設定。
class ReadinessCard extends StatefulWidget {
  const ReadinessCard({
    super.key,
    required this.device,
    required this.location,
  });

  final DeviceStatus device;
  final LocationSource location;

  @override
  State<ReadinessCard> createState() => _ReadinessCardState();
}

class _ReadinessCardState extends State<ReadinessCard> {
  List<ReadinessItem>? _problems;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // 從系統設定回來時重新檢查。
    _lifecycle = AppLifecycleListener(onResume: () => unawaited(_check()));
    unawaited(_check());
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final p = await widget.device.problems();
    if (mounted) setState(() => _problems = p);
  }

  Future<void> _fix(ReadinessItem item) async {
    if (item == ReadinessItem.location || item == ReadinessItem.precise) {
      // 還能詢問時先詢問，被拒絕過才需要到系統設定。
      await widget.location.ensureAccess();
      await _check();
      if (!(_problems?.contains(item) ?? false)) return;
    }
    await widget.device.open(item);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final problems = _problems;
    if (problems == null) return const SizedBox.shrink();
    if (problems.isEmpty) {
      return Row(
        key: const Key('ready-ok'),
        children: [
          const Icon(
            Icons.check_circle_outline,
            size: 18,
            color: NexTakColors.ok,
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(t.readyOk)),
        ],
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              t.readyTitle,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          for (final p in problems)
            ListTile(
              key: Key('ready-${p.name}'),
              leading: const Icon(
                Icons.error_outline,
                color: NexTakColors.warn,
              ),
              title: Text(switch (p) {
                ReadinessItem.location => t.readyLocation,
                ReadinessItem.precise => t.readyPrecise,
                ReadinessItem.gps => t.readyGps,
                ReadinessItem.notifications => t.readyNotifications,
                ReadinessItem.battery => t.readyBattery,
                ReadinessItem.powerSave => t.readyPowerSave,
              }),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => unawaited(_fix(p)),
            ),
        ],
      ),
    );
  }
}
