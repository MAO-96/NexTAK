import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'casualty_controller.dart';
import 'casualty_labels.dart';

/// 9-Line MEDEVAC 填寫畫面（docs/CASUALTY-REPORT.md §3.3）：第 3、5 行由傷患清單計算，
/// 其他行點選；可先送 1–5 行，之後以更新補送。
class NineLinePage extends StatefulWidget {
  const NineLinePage({super.key, required this.controller, this.myLocation});

  final CasualtyController controller;

  /// 自己位置的 MGRS（「用我的位置」與預設值）；沒有定位時為 null。
  final String? myLocation;

  @override
  State<NineLinePage> createState() => _NineLinePageState();
}

class _NineLinePageState extends State<NineLinePage> {
  late NineLineDto _n = widget.controller.draftNineLine();
  late final _loc = TextEditingController(
    text: _n.location ?? widget.myLocation ?? '',
  );
  late final _freq = TextEditingController(text: _n.frequency ?? '');
  late final _call = TextEditingController(text: _n.callsign ?? '');
  late final _line6 = TextEditingController(
    text: _peace ? (_n.security ?? '') : '',
  );
  late final _markText = TextEditingController(
    text: (_n.marking?.startsWith('E ') ?? false)
        ? _n.marking!.substring(2)
        : '',
  );
  late final _line9 = TextEditingController(
    text: _peace ? (_n.line9 ?? '') : '',
  );
  bool _busy = false;

  bool get _peace => widget.controller.settings.peacetime;

  @override
  void dispose() {
    for (final c in [_loc, _freq, _call, _line6, _markText, _line9]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _text(TextEditingController c) {
    final s = c.text.trim();
    return s.isEmpty ? null : s;
  }

  NineLineDto _current() {
    final mark = _n.marking?.substring(0, 1);
    return NineLineDto(
      time: _n.time,
      update: false,
      location: _text(_loc),
      frequency: _text(_freq),
      callsign: _text(_call),
      byPrecedence: _n.byPrecedence,
      equipment: _n.equipment,
      litter: _n.litter,
      ambulatory: _n.ambulatory,
      security: _peace ? _text(_line6) : _n.security,
      marking: mark == 'E' && _text(_markText) != null
          ? 'E ${_text(_markText)}'
          : mark,
      nationality: _n.nationality,
      line9: _peace ? _text(_line9) : _n.line9,
    );
  }

  void _update(NineLineDto Function(NineLineDto) f) =>
      setState(() => _n = f(_current()));

  NineLineDto _copy(
    NineLineDto n, {
    String? equipment,
    String? security,
    bool clearSecurity = false,
    String? marking,
    Uint16List? nationality,
    String? line9,
    bool clearLine9 = false,
  }) => NineLineDto(
    time: n.time,
    update: false,
    location: n.location,
    frequency: n.frequency,
    callsign: n.callsign,
    byPrecedence: n.byPrecedence,
    equipment: equipment ?? n.equipment,
    litter: n.litter,
    ambulatory: n.ambulatory,
    security: clearSecurity ? null : (security ?? n.security),
    marking: marking ?? n.marking,
    nationality: nationality ?? n.nationality,
    line9: clearLine9 ? null : (line9 ?? n.line9),
  );

  Future<void> _send({bool firstFive = false}) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    final r = await widget.controller.sendNineLine(
      _current(),
      firstFive: firstFive,
    );
    if (!mounted) return;
    setState(() => _busy = false);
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

  Future<void> _cancel() async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(t.nineLineCancelConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t.cancel),
          ),
          FilledButton(
            key: const Key('nineline-cancel-confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(t.nineLineCancel),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final r = await widget.controller.cancelNineLine();
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          r == CasualtySendResult.sent ? t.nineLineCancelled : t.casualtyNoLink,
        ),
      ),
    );
    if (r == CasualtySendResult.sent) Navigator.pop(context);
  }

  Widget _line(int n, String title, Widget body, {String? hint}) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('$n · $title', style: Theme.of(context).textTheme.titleMedium),
        if (hint != null)
          Text(hint, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 6),
        body,
      ],
    ),
  );

  Widget _counts(Uint16List counts, String Function(String) label) {
    final parts = [
      for (final (i, c) in counts.indexed)
        if (c > 0)
          '${String.fromCharCode(65 + i)} ${label(String.fromCharCode(65 + i))} × $c',
    ];
    return Text(parts.isEmpty ? '-' : parts.join('、'));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final sent = widget.controller.requestSentMs != null;
    final mark = _n.marking?.substring(0, 1);
    return Scaffold(
      appBar: AppBar(
        title: Text(t.nineLine),
        actions: [
          if (sent)
            IconButton(
              key: const Key('nineline-cancel'),
              tooltip: t.nineLineCancel,
              icon: const Icon(Icons.cancel_schedule_send_outlined),
              onPressed: _busy ? null : () => unawaited(_cancel()),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 120),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(t.nineLineCreated(milTimeLabel(_n.time))),
            ),
            _line(
              1,
              t.nineLine1,
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('nineline-location'),
                      controller: _loc,
                      textCapitalization: TextCapitalization.characters,
                    ),
                  ),
                  if (widget.myLocation case final here?)
                    TextButton(
                      key: const Key('nineline-here'),
                      onPressed: () => setState(() => _loc.text = here),
                      child: Text(t.nineLine1Here),
                    ),
                ],
              ),
            ),
            _line(
              2,
              '${t.nineLine2Freq}／${t.nineLine2Call}',
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('nineline-freq'),
                      controller: _freq,
                      decoration: InputDecoration(labelText: t.nineLine2Freq),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      key: const Key('nineline-call'),
                      controller: _call,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(labelText: t.nineLine2Call),
                    ),
                  ),
                ],
              ),
            ),
            _line(
              3,
              t.nineLine3,
              _counts(
                _n.byPrecedence,
                (c) => t.casualtyPrecedence(
                  PrecedenceDto.values[c.codeUnitAt(0) - 65].name,
                ),
              ),
              hint: t.nineLineCounted,
            ),
            _line(
              4,
              t.nineLine4,
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final c in ['A', 'B', 'C', 'D'])
                    FilterChip(
                      key: Key('nineline-equip-$c'),
                      label: Text('$c ${t.nineLineEquipment(c)}'),
                      selected: _n.equipment.contains(c),
                      onSelected: (on) => _update((n) {
                        var e = n.equipment.replaceAll(c, '');
                        if (on) {
                          // A（無）與其他裝備互斥。
                          e = c == 'A' ? 'A' : e.replaceAll('A', '') + c;
                        }
                        final sorted = (e.split('')..sort()).join();
                        return _copy(n, equipment: sorted);
                      }),
                    ),
                ],
              ),
            ),
            _line(
              5,
              t.nineLine5,
              Text(
                [
                  if (_n.litter > 0)
                    '${t.casualtyTransport('litter')} × ${_n.litter}',
                  if (_n.ambulatory > 0)
                    '${t.casualtyTransport('ambulatory')} × ${_n.ambulatory}',
                ].join('、').ifEmpty('-'),
              ),
              hint: t.nineLineCounted,
            ),
            _line(
              6,
              _peace ? t.nineLine6Peace : t.nineLine6War,
              _peace
                  ? TextField(key: const Key('nineline-6'), controller: _line6)
                  : Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in ['N', 'P', 'E', 'X'])
                          ChoiceChip(
                            key: Key('nineline-sec-$c'),
                            label: Text('$c ${t.nineLineSecurity(c)}'),
                            selected: _n.security == c,
                            onSelected: (on) => _update(
                              (n) => on
                                  ? _copy(n, security: c)
                                  : _copy(n, clearSecurity: true),
                            ),
                          ),
                      ],
                    ),
            ),
            _line(
              7,
              t.nineLine7,
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final c in ['A', 'B', 'C', 'D', 'E'])
                        ChoiceChip(
                          key: Key('nineline-mark-$c'),
                          label: Text('$c ${t.nineLineMarking(c)}'),
                          selected: mark == c,
                          onSelected: (_) =>
                              _update((n) => _copy(n, marking: c)),
                        ),
                    ],
                  ),
                  if (mark == 'E')
                    TextField(
                      key: const Key('nineline-mark-text'),
                      controller: _markText,
                      textCapitalization: TextCapitalization.characters,
                      decoration: InputDecoration(
                        hintText: t.casualtyOtherHint,
                      ),
                    ),
                ],
              ),
            ),
            _line(
              8,
              t.nineLine8,
              Column(
                children: [
                  for (final (i, c) in ['A', 'B', 'C', 'D', 'E'].indexed)
                    Row(
                      children: [
                        Expanded(child: Text('$c ${t.nineLineNationality(c)}')),
                        IconButton(
                          key: Key('nineline-nat-$c-minus'),
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: _n.nationality[i] == 0
                              ? null
                              : () => _update((n) {
                                  final v = Uint16List.fromList(n.nationality);
                                  v[i]--;
                                  return _copy(n, nationality: v);
                                }),
                        ),
                        Text('${_n.nationality[i]}'),
                        IconButton(
                          key: Key('nineline-nat-$c-plus'),
                          icon: const Icon(Icons.add_circle_outline),
                          onPressed: () => _update((n) {
                            final v = Uint16List.fromList(n.nationality);
                            v[i]++;
                            return _copy(n, nationality: v);
                          }),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            _line(
              9,
              _peace ? t.nineLine9Peace : t.nineLine9War,
              _peace
                  ? TextField(key: const Key('nineline-9'), controller: _line9)
                  : Wrap(
                      spacing: 6,
                      children: [
                        for (final c in ['N', 'B', 'C'])
                          FilterChip(
                            key: Key('nineline-cbrn-$c'),
                            label: Text('$c ${t.nineLineCbrn(c)}'),
                            selected: _n.line9?.contains(c) ?? false,
                            onSelected: (on) => _update((n) {
                              final set = {...?n.line9?.split('')}..remove(' ');
                              on ? set.add(c) : set.remove(c);
                              final s = [
                                for (final x in ['N', 'B', 'C'])
                                  if (set.contains(x)) x,
                              ].join();
                              return s.isEmpty
                                  ? _copy(n, clearLine9: true)
                                  : _copy(n, line9: s);
                            }),
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  key: const Key('nineline-send-first'),
                  onPressed: _busy
                      ? null
                      : () => unawaited(_send(firstFive: true)),
                  child: Text(t.nineLineSendFirst),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('nineline-send'),
                  onPressed: _busy ? null : () => unawaited(_send()),
                  icon: const Icon(Icons.send),
                  label: Text(t.casualtySend),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}
