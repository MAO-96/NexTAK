import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'casualty_controller.dart';
import 'casualty_labels.dart';
import 'mist_editor_page.dart';
import 'nine_line_page.dart';

/// 傷患回報主頁：自己的傷患（新增、填寫 MIST、送出、9-Line）與收到的回報。
class CasualtyPage extends StatelessWidget {
  const CasualtyPage({
    super.key,
    required this.controller,
    this.position,
    this.myMgrs,
    this.initialTab = 0,
  });

  final CasualtyController controller;

  /// 新增傷患的位置（自己的位置或地圖上點的位置）。
  final (double, double)? position;

  /// 自己位置的 MGRS（9-Line 第 1 行）。
  final String? myMgrs;
  final int initialTab;

  /// 新增一位傷患並直接開啟填寫畫面。
  static Future<void> addAndEdit(
    BuildContext context,
    CasualtyController controller, {
    (double, double)? position,
  }) async {
    final c = await controller.add(lat: position?.$1, lon: position?.$2);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MistEditorPage(controller: controller, id: c.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      initialIndex: initialTab,
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) => Scaffold(
          appBar: AppBar(
            title: Text(t.casualty),
            actions: [
              IconButton(
                key: const Key('casualty-settings'),
                tooltip: t.casualtySettings,
                icon: const Icon(Icons.tune),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        CasualtySettingsPage(controller: controller),
                  ),
                ),
              ),
            ],
            bottom: TabBar(
              tabs: [
                Tab(text: t.casualtyMine),
                Tab(
                  key: const Key('casualty-tab-received'),
                  text: controller.received.isEmpty
                      ? t.casualtyReceived
                      : '${t.casualtyReceived} (${controller.received.length})',
                ),
              ],
            ),
          ),
          body: TabBarView(
            children: [
              _MineTab(controller: controller, myMgrs: myMgrs),
              _ReceivedTab(controller: controller),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            key: const Key('casualty-add'),
            onPressed: () =>
                unawaited(addAndEdit(context, controller, position: position)),
            icon: const Icon(Icons.add),
            label: Text(t.casualtyNew),
          ),
        ),
      ),
    );
  }
}

class _MineTab extends StatelessWidget {
  const _MineTab({required this.controller, this.myMgrs});

  final CasualtyController controller;
  final String? myMgrs;

  Future<void> _delete(BuildContext context, OwnCasualty c) async {
    final t = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        content: Text(t.casualtyDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('casualty-delete-confirm'),
            onPressed: () => Navigator.pop(d, true),
            child: Text(t.delete),
          ),
        ],
      ),
    );
    if (ok == true) await controller.remove(c.id);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final list = controller.casualties;
    final request = controller.request;
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        ListTile(
          key: const Key('casualty-nineline'),
          leading: const Icon(Icons.local_hospital_outlined),
          title: Text(t.nineLine),
          subtitle: request == null
              ? null
              : Text(t.nineLineCreated(milTimeLabel(request.time))),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  NineLinePage(controller: controller, myLocation: myMgrs),
            ),
          ),
        ),
        const Divider(),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(t.casualtyEmpty),
          ),
        for (final c in list)
          ListTile(
            key: Key('casualty-${c.id}'),
            leading: CircleAvatar(
              backgroundColor: c.mist.precedence == null
                  ? Colors.grey
                  : precedenceColor(c.mist.precedence!),
              foregroundColor: Colors.white,
              child: Text(
                c.mist.precedence == null
                    ? '?'
                    : precedenceCode(c.mist.precedence!),
              ),
            ),
            title: Text(t.casualtyNumber(c.seq)),
            subtitle: Text(
              [
                mistSummary(t, c.mist),
                if (c.sentMs case final ms?)
                  t.casualtySentAt(
                    TimeOfDay.fromDateTime(
                      DateTime.fromMillisecondsSinceEpoch(ms),
                    ).format(context),
                  )
                else
                  t.casualtyNotSent,
              ].where((s) => s.isNotEmpty).join('\n'),
            ),
            isThreeLine: true,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    MistEditorPage(controller: controller, id: c.id),
              ),
            ),
            trailing: IconButton(
              key: Key('casualty-delete-${c.id}'),
              tooltip: t.delete,
              icon: const Icon(Icons.delete_outline),
              onPressed: () => unawaited(_delete(context, c)),
            ),
          ),
      ],
    );
  }
}

class _ReceivedTab extends StatelessWidget {
  const _ReceivedTab({required this.controller});

  final CasualtyController controller;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final list = controller.received;
    if (list.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Text(t.casualtyReceivedEmpty),
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        for (final r in list)
          ListTile(
            key: Key('received-${r.key}'),
            leading: Icon(
              r.nineLine != null ? Icons.local_hospital : Icons.personal_injury,
              color: r.mist?.precedence == null
                  ? null
                  : precedenceColor(r.mist!.precedence!),
            ),
            title: Text(
              r.nineLine != null
                  ? '${t.nineLine} · ${milTimeLabel(r.nineLine!.time)}'
                  : t.casualtyMist(r.mist!.seq, r.mist!.total),
            ),
            subtitle: Text(
              [
                t.casualtyFrom(r.callsign),
                if (r.mist case final m?) mistSummary(t, m),
              ].where((s) => s.isNotEmpty).join('\n'),
            ),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => ReceivedReportPage(report: r),
              ),
            ),
          ),
      ],
    );
  }
}

/// 收到的回報：依介面語言顯示各欄位，並保留原文。
class ReceivedReportPage extends StatelessWidget {
  const ReceivedReportPage({super.key, required this.report});

  final ReceivedReport report;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final rows = <(String, String)>[];
    if (report.mist case final m?) {
      rows.addAll([
        (
          t.casualtyPrecedenceTitle,
          m.precedence == null
              ? '-'
              : '${precedenceCode(m.precedence!)} ${precedenceLabel(t, m.precedence!)}',
        ),
        (
          t.casualtyTransportTitle,
          m.transport == null ? '-' : transportLabel(t, m.transport!),
        ),
        (
          t.casualtyMechanismTitle,
          m.mechanisms.map((c) => mechanismLabel(t, c)).join('、').orDash,
        ),
        (
          t.casualtyInjuriesTitle,
          m.injuries.map((i) => injuryText(t, i)).join('\n').orDash,
        ),
        (
          t.casualtySignsTitle,
          [
            if (m.vitals.avpu case final a?)
              '${t.casualtyAvpuTitle}：${t.casualtyAvpu(a.name)}',
            if (m.vitals.breathing case final b?)
              '${t.casualtyBreathingTitle}：${t.casualtyBreathing(b.name)}',
            if (m.vitals.rr case final rr?) '${t.casualtyRr}：$rr',
            if (m.vitals.hr case final hr?) '${t.casualtyHr}：$hr',
            if (m.vitals.radial case final r?)
              '${t.casualtyRadialTitle}：${r ? t.casualtyRadialYes : t.casualtyRadialNo}',
          ].join('\n').orDash,
        ),
        (
          t.casualtyTreatmentTitle,
          m.treatments.map((x) => treatmentText(t, x)).join('\n').orDash,
        ),
        if (m.remarks.isNotEmpty) (t.casualtyRemarks, m.remarks),
      ]);
    }
    if (report.nineLine case final n?) {
      String counts(List<int> c, String Function(String) label) => [
        for (final (i, v) in c.indexed)
          if (v > 0)
            '${String.fromCharCode(65 + i)} ${label(String.fromCharCode(65 + i))} × $v',
      ].join('、').orDash;
      rows.addAll([
        ('1 ${t.nineLine1}', n.location ?? '-'),
        (
          '2 ${t.nineLine2Freq}／${t.nineLine2Call}',
          '${n.frequency ?? '-'} ${n.callsign ?? ''}'.trim(),
        ),
        (
          '3 ${t.nineLine3}',
          counts(
            n.byPrecedence,
            (c) => t.casualtyPrecedence(
              PrecedenceDto.values[c.codeUnitAt(0) - 65].name,
            ),
          ),
        ),
        (
          '4 ${t.nineLine4}',
          n.equipment
              .split('')
              .map((c) => '$c ${t.nineLineEquipment(c)}')
              .join('、')
              .orDash,
        ),
        (
          '5 ${t.nineLine5}',
          [
            if (n.litter > 0) '${t.casualtyTransport('litter')} × ${n.litter}',
            if (n.ambulatory > 0)
              '${t.casualtyTransport('ambulatory')} × ${n.ambulatory}',
          ].join('、').orDash,
        ),
        (
          '6 ${t.nineLine6War}',
          n.security == null
              ? '-'
              : (n.security!.length == 1
                    ? '${n.security} ${t.nineLineSecurity(n.security!)}'
                    : n.security!),
        ),
        (
          '7 ${t.nineLine7}',
          n.marking == null
              ? '-'
              : '${n.marking} ${n.marking!.length == 1 ? t.nineLineMarking(n.marking!) : ''}'
                    .trim(),
        ),
        ('8 ${t.nineLine8}', counts(n.nationality, t.nineLineNationality)),
        ('9 ${t.nineLine9War}', n.line9 ?? '-'),
      ]);
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(
          report.nineLine != null
              ? t.nineLine
              : t.casualtyMist(report.mist!.seq, report.mist!.total),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.casualtyFrom(report.callsign)),
            const SizedBox(height: 12),
            for (final (k, v) in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(k, style: Theme.of(context).textTheme.labelLarge),
                    Text(v),
                  ],
                ),
              ),
            const Divider(),
            Text(t.casualtyRaw, style: Theme.of(context).textTheme.labelLarge),
            SelectableText(
              report.raw,
              key: const Key('received-raw'),
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 傷患回報設定：時區、平時／戰時版、第 2 行預設值。
class CasualtySettingsPage extends StatefulWidget {
  const CasualtySettingsPage({super.key, required this.controller});

  final CasualtyController controller;

  @override
  State<CasualtySettingsPage> createState() => _CasualtySettingsPageState();
}

class _CasualtySettingsPageState extends State<CasualtySettingsPage> {
  late CasualtySettings _s = widget.controller.settings;
  late final _freq = TextEditingController(text: _s.frequency);
  late final _call = TextEditingController(text: _s.callsign);

  @override
  void dispose() {
    _freq.dispose();
    _call.dispose();
    super.dispose();
  }

  void _save({bool? zulu, bool? peacetime}) {
    setState(() {
      _s = CasualtySettings(
        zulu: zulu ?? _s.zulu,
        peacetime: peacetime ?? _s.peacetime,
        frequency: _freq.text.trim(),
        callsign: _call.text.trim(),
      );
    });
    unawaited(widget.controller.saveSettings(_s));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.casualtySettings)),
      body: SafeArea(
        child: ListView(
          children: [
            SwitchListTile(
              key: const Key('casualty-zulu'),
              title: Text(t.casualtyZulu),
              subtitle: Text(t.casualtyZuluHint),
              value: _s.zulu,
              onChanged: (v) => _save(zulu: v),
            ),
            SwitchListTile(
              key: const Key('casualty-peacetime'),
              title: Text(t.casualtyPeacetime),
              subtitle: Text(t.casualtyPeacetimeHint),
              value: _s.peacetime,
              onChanged: (v) => _save(peacetime: v),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('casualty-default-freq'),
                controller: _freq,
                decoration: InputDecoration(labelText: t.casualtyDefaultFreq),
                onChanged: (_) => _save(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                key: const Key('casualty-default-call'),
                controller: _call,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(labelText: t.casualtyDefaultCall),
                onChanged: (_) => _save(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

extension on String {
  String get orDash => isEmpty ? '-' : this;
}
