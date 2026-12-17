import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../ui/theme.dart';
import 'wipe.dart';

/// 清除本機資料（ROADMAP 1.6）：說明會刪除什麼、可選擇保留地圖，確認兩次後清除並結束 App。
class WipePage extends StatefulWidget {
  const WipePage({super.key, required this.wiper});

  final DataWiper wiper;

  @override
  State<WipePage> createState() => _WipePageState();
}

class _WipePageState extends State<WipePage> {
  bool _includeMaps = false;
  bool _busy = false;

  Future<void> _start() async {
    final t = AppLocalizations.of(context);
    final first = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.wipeConfirmTitle),
        content: Text(_includeMaps ? t.wipeConfirmAll : t.wipeConfirmKeepMaps),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t.cancel),
          ),
          TextButton(
            key: const Key('wipe-confirm-1'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(t.wipeContinue),
          ),
        ],
      ),
    );
    if (first != true || !mounted) return;
    // 第二次確認要長按，避免連點誤觸。
    final second = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t.wipeFinalTitle),
        content: Text(t.wipeFinalBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('wipe-confirm-2'),
            style: FilledButton.styleFrom(
              backgroundColor: NexTakColors.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () {},
            onLongPress: () => Navigator.of(context).pop(true),
            child: Text(t.wipeHold),
          ),
        ],
      ),
    );
    if (second != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.wiper.wipe(includeMaps: _includeMaps);
    } catch (_) {
      // 清除步驟本身已各自容錯；萬一仍出錯，讓使用者可以再試一次。
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.wipeTitle)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.wipeIntro),
            const SizedBox(height: 12),
            for (final item in [
              t.wipeItemTak,
              t.wipeItemMesh,
              t.wipeItemData,
              t.wipeItemIdentity,
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.delete_outline, size: 20),
                    const SizedBox(width: 8),
                    Expanded(child: Text(item)),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            SwitchListTile(
              key: const Key('wipe-include-maps'),
              contentPadding: EdgeInsets.zero,
              title: Text(t.wipeIncludeMaps),
              subtitle: Text(t.wipeIncludeMapsHint),
              value: _includeMaps,
              onChanged: _busy ? null : (v) => setState(() => _includeMaps = v),
            ),
            const SizedBox(height: 8),
            Text(t.wipeNote, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('wipe-start'),
              style: FilledButton.styleFrom(
                backgroundColor: NexTakColors.danger,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(kNexTakTouch),
              ),
              onPressed: _busy ? null : () => unawaited(_start()),
              icon: _busy
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_forever),
              label: Text(_busy ? t.wipeRunning : t.wipeStart),
            ),
          ],
        ),
      ),
    );
  }
}
