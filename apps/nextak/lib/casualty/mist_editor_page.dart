import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'casualty_controller.dart';
import 'casualty_labels.dart';

/// 一位傷患的 MIST 填寫畫面（docs/CASUALTY-REPORT.md §3.2）：全部點選，每次修改即存檔；
/// 只有後送等級與搬運方式必填。
class MistEditorPage extends StatefulWidget {
  const MistEditorPage({super.key, required this.controller, required this.id});

  final CasualtyController controller;
  final String id;

  @override
  State<MistEditorPage> createState() => _MistEditorPageState();
}

class _MistEditorPageState extends State<MistEditorPage> {
  late MistDto _m;
  late final _remarks = TextEditingController(text: _m.remarks);
  late final _rr = TextEditingController(text: _m.vitals.rr?.toString() ?? '');
  late final _hr = TextEditingController(text: _m.vitals.hr?.toString() ?? '');
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _m =
        widget.controller.byId(widget.id)?.mist ??
        CasualtyController.emptyMist();
  }

  @override
  void dispose() {
    _remarks.dispose();
    _rr.dispose();
    _hr.dispose();
    super.dispose();
  }

  void _set({
    PrecedenceDto? precedence,
    TransportDto? transport,
    List<String>? mechanisms,
    List<InjuryDto>? injuries,
    VitalsDto? vitals,
    List<TreatmentDto>? treatments,
    String? remarks,
  }) {
    setState(() {
      _m = MistDto(
        seq: _m.seq,
        total: _m.total,
        precedence: precedence ?? _m.precedence,
        transport: transport ?? _m.transport,
        mechanisms: mechanisms ?? _m.mechanisms,
        injuries: injuries ?? _m.injuries,
        vitals: vitals ?? _m.vitals,
        treatments: treatments ?? _m.treatments,
        remarks: remarks ?? _m.remarks,
        update: false,
      );
    });
    unawaited(widget.controller.save(widget.id, _m));
  }

  void _setVitals({
    AvpuDto? avpu,
    BreathingDto? breathing,
    bool? radial,
    int? rr,
    int? hr,
    bool clearRr = false,
    bool clearHr = false,
  }) {
    final v = _m.vitals;
    _set(
      vitals: VitalsDto(
        avpu: avpu ?? v.avpu,
        breathing: breathing ?? v.breathing,
        radial: radial ?? v.radial,
        rr: clearRr ? null : (rr ?? v.rr),
        hr: clearHr ? null : (hr ?? v.hr),
      ),
    );
  }

  Future<void> _send() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    final r = await widget.controller.sendMist(widget.id);
    if (!mounted) return;
    setState(() => _sending = false);
    if (r == CasualtySendResult.sent) unawaited(HapticFeedback.mediumImpact());
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (r) {
          CasualtySendResult.sent => t.casualtySent,
          CasualtySendResult.noLink => t.casualtyNoLink,
          CasualtySendResult.incomplete => t.casualtyIncomplete,
          CasualtySendResult.tooLong => t.casualtyTooLong,
        }),
      ),
    );
  }

  Future<void> _editInjury([int? index]) async {
    final result = await showDialog<InjuryDto>(
      context: context,
      builder: (_) =>
          InjuryDialog(initial: index == null ? null : _m.injuries[index]),
    );
    if (result == null) return;
    final list = List.of(_m.injuries);
    if (index == null) {
      list.add(result);
    } else {
      list[index] = result;
    }
    // 截肢、出血與頭頸胸腹排前面（docs/CASUALTY-REPORT.md §3.2）。
    int rank(InjuryDto i) {
      if (i.kinds.contains('AMP')) return 0;
      if (i.kinds.contains('BLEED')) return 1;
      if (const {'HEAD', 'NECK', 'CHEST', 'ABD'}.contains(i.site.region)) {
        return 2;
      }
      return 3;
    }

    final ordered = [for (final (k, i) in list.indexed) (rank(i), k, i)]
      ..sort((a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2 - b.$2);
    _set(injuries: [for (final e in ordered) e.$3]);
  }

  Future<void> _toggleTreatment(String code, bool on) async {
    final list = List.of(_m.treatments);
    if (!on) {
      list.removeWhere((x) => x.code == code);
      _set(treatments: list);
      return;
    }
    if (code == 'TQ') {
      final site = await showDialog<SiteDto>(
        context: context,
        builder: (_) => const TourniquetDialog(),
      );
      if (site == null) return;
      // 點下去自動記錄時間。
      list.add(
        TreatmentDto(code: 'TQ', site: site, time: widget.controller.nowTime()),
      );
    } else {
      list.add(TreatmentDto(code: code));
    }
    _set(treatments: list);
  }

  Future<void> _addOther({required bool treatment}) async {
    final t = AppLocalizations.of(context);
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.casualtyOther),
        content: TextField(
          key: const Key('casualty-other-text'),
          controller: c,
          autofocus: true,
          maxLength: 30,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(hintText: t.casualtyOtherHint),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('casualty-other-ok'),
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: Text(t.save),
          ),
        ],
      ),
    );
    c.dispose();
    if (text == null || text.isEmpty) return;
    if (treatment) {
      _set(
        treatments: [
          ..._m.treatments,
          TreatmentDto(code: text),
        ],
      );
    } else {
      _set(mechanisms: [..._m.mechanisms, text]);
    }
  }

  Widget _title(String s) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
    child: Text(s, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _wrap(List<Widget> children) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Wrap(spacing: 8, runSpacing: 8, children: children),
  );

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = widget.controller.byId(widget.id);
    final v = _m.vitals;
    final otherMech = _m.mechanisms.where((x) => !mechanismCodes.contains(x));
    final otherTreat = _m.treatments.where(
      (x) => !treatmentCodes.contains(x.code),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(c == null ? t.casualty : t.casualtyNumber(c.seq)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              key: const Key('mist-send'),
              onPressed: _sending ? null : () => unawaited(_send()),
              icon: const Icon(Icons.send),
              label: Text(t.casualtySend),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            _title(t.casualtyPrecedenceTitle),
            _wrap([
              for (final p in PrecedenceDto.values)
                ChoiceChip(
                  key: Key('mist-precedence-${p.name}'),
                  label: Text('${precedenceCode(p)} ${precedenceLabel(t, p)}'),
                  selected: _m.precedence == p,
                  selectedColor: precedenceColor(p).withValues(alpha: 0.35),
                  onSelected: (_) => _set(precedence: p),
                ),
            ]),
            _title(t.casualtyTransportTitle),
            _wrap([
              for (final x in TransportDto.values)
                ChoiceChip(
                  key: Key('mist-transport-${x.name}'),
                  label: Text(transportLabel(t, x)),
                  selected: _m.transport == x,
                  onSelected: (_) => _set(transport: x),
                ),
            ]),
            _title(t.casualtyMechanismTitle),
            _wrap([
              for (final code in mechanismCodes)
                FilterChip(
                  key: Key('mist-mech-$code'),
                  label: Text(mechanismLabel(t, code)),
                  selected: _m.mechanisms.contains(code),
                  onSelected: (on) => _set(
                    mechanisms: on
                        ? [..._m.mechanisms, code]
                        : [..._m.mechanisms.where((x) => x != code)],
                  ),
                ),
              for (final o in otherMech)
                InputChip(
                  label: Text(o),
                  onDeleted: () =>
                      _set(mechanisms: [..._m.mechanisms.where((x) => x != o)]),
                ),
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: Text(t.casualtyOther),
                onPressed: () => unawaited(_addOther(treatment: false)),
              ),
            ]),
            _title(t.casualtyInjuriesTitle),
            for (final (k, i) in _m.injuries.indexed)
              ListTile(
                key: Key('mist-injury-$k'),
                leading: const Icon(Icons.personal_injury_outlined),
                title: Text(injuryText(t, i)),
                onTap: () => unawaited(_editInjury(k)),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: t.delete,
                  onPressed: () =>
                      _set(injuries: [..._m.injuries]..removeAt(k)),
                ),
              ),
            _wrap([
              ActionChip(
                key: const Key('mist-add-injury'),
                avatar: const Icon(Icons.add, size: 18),
                label: Text(t.casualtyAddInjury),
                onPressed: () => unawaited(_editInjury()),
              ),
            ]),
            _title(t.casualtySignsTitle),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(t.casualtyAvpuTitle),
            ),
            const SizedBox(height: 4),
            _wrap([
              for (final a in AvpuDto.values)
                ChoiceChip(
                  key: Key('mist-avpu-${a.name}'),
                  label: Text(
                    '${a.name[0].toUpperCase()} ${t.casualtyAvpu(a.name)}',
                  ),
                  selected: v.avpu == a,
                  onSelected: (_) => _setVitals(avpu: a),
                ),
            ]),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(t.casualtyBreathingTitle),
            ),
            const SizedBox(height: 4),
            _wrap([
              for (final b in BreathingDto.values)
                ChoiceChip(
                  key: Key('mist-breathing-${b.name}'),
                  label: Text(t.casualtyBreathing(b.name)),
                  selected: v.breathing == b,
                  onSelected: (_) => _setVitals(breathing: b),
                ),
            ]),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(t.casualtyRadialTitle),
            ),
            const SizedBox(height: 4),
            _wrap([
              ChoiceChip(
                key: const Key('mist-radial-yes'),
                label: Text(t.casualtyRadialYes),
                selected: v.radial == true,
                onSelected: (_) => _setVitals(radial: true),
              ),
              ChoiceChip(
                key: const Key('mist-radial-no'),
                label: Text(t.casualtyRadialNo),
                selected: v.radial == false,
                onSelected: (_) => _setVitals(radial: false),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('mist-rr'),
                      controller: _rr,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      decoration: InputDecoration(labelText: t.casualtyRr),
                      onChanged: (s) => s.isEmpty
                          ? _setVitals(clearRr: true)
                          : _setVitals(rr: int.parse(s)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: TextField(
                      key: const Key('mist-hr'),
                      controller: _hr,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      decoration: InputDecoration(labelText: t.casualtyHr),
                      onChanged: (s) => s.isEmpty
                          ? _setVitals(clearHr: true)
                          : _setVitals(hr: int.parse(s)),
                    ),
                  ),
                ],
              ),
            ),
            _title(t.casualtyTreatmentTitle),
            _wrap([
              // 止血帶可以有多條（不同肢體），每條各自記錄時間、各自刪除。
              ActionChip(
                key: const Key('mist-treat-TQ'),
                avatar: const Icon(Icons.add, size: 18),
                label: Text(treatmentLabel(t, 'TQ')),
                onPressed: () => unawaited(_toggleTreatment('TQ', true)),
              ),
              for (final (k, x) in _m.treatments.indexed)
                if (x.code == 'TQ')
                  InputChip(
                    key: Key('mist-tq-$k'),
                    label: Text(treatmentText(t, x)),
                    selected: true,
                    onDeleted: () =>
                        _set(treatments: [..._m.treatments]..removeAt(k)),
                  ),
              for (final code in treatmentCodes)
                if (code != 'TQ')
                  FilterChip(
                    key: Key('mist-treat-${code.replaceAll('/', '')}'),
                    label: Text(treatmentLabel(t, code)),
                    selected: _m.treatments.any((x) => x.code == code),
                    onSelected: (on) => unawaited(_toggleTreatment(code, on)),
                  ),
              for (final o in otherTreat)
                InputChip(
                  label: Text(o.code),
                  onDeleted: () =>
                      _set(treatments: [..._m.treatments.where((x) => x != o)]),
                ),
              ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: Text(t.casualtyOther),
                onPressed: () => unawaited(_addOther(treatment: true)),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: TextField(
                key: const Key('mist-remarks'),
                controller: _remarks,
                maxLength: 60,
                decoration: InputDecoration(labelText: t.casualtyRemarks),
                onChanged: (s) => _set(remarks: s),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 選一處傷勢：部位（有左右之分的要選左右）與傷情。
class InjuryDialog extends StatefulWidget {
  const InjuryDialog({super.key, this.initial});

  final InjuryDto? initial;

  @override
  State<InjuryDialog> createState() => _InjuryDialogState();
}

class _InjuryDialogState extends State<InjuryDialog> {
  late String? _region = widget.initial?.site.region;
  late SideDto? _side = widget.initial?.site.side;
  late final Set<String> _kinds = {...?widget.initial?.kinds};

  bool get _valid =>
      _region != null &&
      _kinds.isNotEmpty &&
      (!sidedRegions.contains(_region) || _side != null);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final sided = sidedRegions.contains(_region);
    return AlertDialog(
      title: Text(t.casualtyEditInjury),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(t.casualtyRegionTitle),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final r in [...frontRegions, ...backRegions])
                  ChoiceChip(
                    key: Key('injury-region-$r'),
                    label: Text(regionLabel(t, r)),
                    selected: _region == r,
                    onSelected: (_) => setState(() {
                      _region = r;
                      if (!sidedRegions.contains(r)) _side = null;
                    }),
                  ),
              ],
            ),
            if (sided) ...[
              const SizedBox(height: 12),
              Text(t.casualtySide),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                children: [
                  for (final s in SideDto.values)
                    ChoiceChip(
                      key: Key('injury-side-${s.name}'),
                      label: Text(
                        s == SideDto.left ? t.casualtyLeft : t.casualtyRight,
                      ),
                      selected: _side == s,
                      onSelected: (_) => setState(() => _side = s),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Text(t.casualtyInjuryKindTitle),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in injuryCodes)
                  FilterChip(
                    key: Key('injury-kind-$k'),
                    label: Text(injuryLabel(t, k)),
                    selected: _kinds.contains(k),
                    onSelected: (on) =>
                        setState(() => on ? _kinds.add(k) : _kinds.remove(k)),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('injury-ok'),
          onPressed: _valid
              ? () => Navigator.pop(
                  context,
                  InjuryDto(
                    site: SiteDto(side: _side, region: _region!),
                    kinds: [
                      for (final k in injuryCodes)
                        if (_kinds.contains(k)) k,
                      ..._kinds.where((k) => !injuryCodes.contains(k)),
                    ],
                  ),
                )
              : null,
          child: Text(t.save),
        ),
      ],
    );
  }
}

/// 止血帶位置：四肢之一與左右。
class TourniquetDialog extends StatefulWidget {
  const TourniquetDialog({super.key});

  @override
  State<TourniquetDialog> createState() => _TourniquetDialogState();
}

class _TourniquetDialogState extends State<TourniquetDialog> {
  String? _region;
  SideDto? _side;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.casualtyTqSite),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 6,
            children: [
              for (final s in SideDto.values)
                ChoiceChip(
                  key: Key('tq-side-${s.name}'),
                  label: Text(
                    s == SideDto.left ? t.casualtyLeft : t.casualtyRight,
                  ),
                  selected: _side == s,
                  onSelected: (_) => setState(() => _side = s),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final r in tourniquetRegions)
                ChoiceChip(
                  key: Key('tq-region-$r'),
                  label: Text(regionLabel(t, r)),
                  selected: _region == r,
                  onSelected: (_) => setState(() => _region = r),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t.cancel),
        ),
        FilledButton(
          key: const Key('tq-ok'),
          onPressed: _region != null && _side != null
              ? () => Navigator.pop(
                  context,
                  SiteDto(side: _side, region: _region!),
                )
              : null,
          child: Text(t.save),
        ),
      ],
    );
  }
}
