import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../ui/theme.dart';
import 'lobby_api.dart';
import 'lobby_controller.dart';
import 'lobby_widgets.dart';

/// 登錄或修改場地資料。
class VenueEditPage extends StatefulWidget {
  const VenueEditPage({super.key, required this.controller, this.venue});

  final LobbyController controller;

  /// 要修改的場地；null 時登錄新場地。
  final Venue? venue;

  /// 解析「緯度, 經度」；空白回傳 (null, null)，格式錯誤回傳 null。
  static (double?, double?)? parsePosition(String text) {
    if (text.trim().isEmpty) return (null, null);
    final p = text.split(',').map((s) => double.tryParse(s.trim())).toList();
    if (p case [final lat?, final lon?]
        when lat.abs() <= 90 && lon.abs() <= 180) {
      return (lat, lon);
    }
    return null;
  }

  @override
  State<VenueEditPage> createState() => _VenueEditPageState();
}

class _VenueEditPageState extends State<VenueEditPage> {
  late final Venue? _v = widget.venue;
  late final _name = TextEditingController(text: _v?.name);
  late final _area = TextEditingController(text: _v?.area);
  late final _fee = TextEditingController(text: _v?.fee);
  late final _intro = TextEditingController(text: _v?.intro);
  late final _rules = TextEditingController(text: _v?.rules);
  late final _position = TextEditingController(
    text: _v?.lat == null ? '' : '${_v!.lat}, ${_v.lon}',
  );
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _area, _fee, _intro, _rules, _position]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final api = widget.controller.api;
    final at = VenueEditPage.parsePosition(_position.text);
    if (api == null || at == null) return;
    setState(() => _saving = true);
    final ok = await runVenueAction(
      context,
      () => api.saveVenue(
        Venue(
          id: _v?.id ?? '',
          name: _name.text.trim(),
          area: _area.text.trim(),
          intro: _intro.text.trim(),
          fee: _fee.text.trim(),
          rules: _rules.text.trim(),
          lat: at.$1,
          lon: at.$2,
        ),
      ),
    );
    if (ok) await widget.controller.refresh();
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final badPosition = VenueEditPage.parsePosition(_position.text) == null;
    Widget field(
      String key,
      TextEditingController c,
      String label, {
      int max = 60,
      int lines = 1,
      String? error,
    }) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        key: Key(key),
        controller: c,
        maxLength: max,
        minLines: 1,
        maxLines: lines,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          counterText: '',
          errorText: error,
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: Text(_v?.name ?? t.lobbyAddVenue)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            field('venue-name', _name, t.venueName),
            field('venue-area', _area, t.venueArea),
            field(
              'venue-position',
              _position,
              t.venuePosition,
              error: badPosition ? t.venuePositionInvalid : null,
            ),
            field('venue-fee', _fee, t.venueFee, max: 500, lines: 4),
            field('venue-intro', _intro, t.venueIntro, max: 2000, lines: 8),
            field('venue-rules', _rules, t.venueRules, max: 4000, lines: 12),
            Text(
              _v == null ? t.venuePending : t.venueReverify,
              style: const TextStyle(color: NexTakColors.textDim),
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const Key('venue-save'),
              onPressed: _saving || badPosition || _name.text.trim().isEmpty
                  ? null
                  : () => unawaited(_save()),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(kNexTakTouch),
              ),
              child: Text(t.save),
            ),
          ],
        ),
      ),
    );
  }
}

/// 工作人員清單，僅業者可用。
class VenueStaffPage extends StatefulWidget {
  const VenueStaffPage({super.key, required this.api, required this.venue});

  final LobbyApi api;
  final Venue venue;

  @override
  State<VenueStaffPage> createState() => _VenueStaffPageState();
}

class _VenueStaffPageState extends State<VenueStaffPage> {
  List<StaffMember> _staff = const [];
  final _login = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_load()));
  }

  @override
  void dispose() {
    _login.dispose();
    super.dispose();
  }

  Future<void> _load() => runVenueAction(context, () async {
    final s = await widget.api.staff(widget.venue.id);
    if (mounted) setState(() => _staff = s);
  });

  Future<void> _add() async {
    final ok = await runVenueAction(
      context,
      () => widget.api.addStaff(widget.venue.id, _login.text.trim()),
    );
    if (!ok || !mounted) return;
    _login.clear();
    await _load();
  }

  Future<void> _remove(StaffMember s) async {
    await runVenueAction(
      context,
      () => widget.api.removeStaff(widget.venue.id, s.account.id),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.venueStaff)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(t.venueStaffHint),
            const SizedBox(height: 16),
            for (final s in _staff)
              ListTile(
                title: Text(s.account.callsign),
                subtitle: Text(
                  '${s.account.login} · ${s.owner ? t.venueOwner : t.venueStaff}',
                ),
                trailing: s.owner
                    ? null
                    : IconButton(
                        key: Key('staff-remove-${s.account.login}'),
                        tooltip: t.venueRemove,
                        icon: const Icon(Icons.person_remove_outlined),
                        onPressed: () => unawaited(_remove(s)),
                      ),
              ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('staff-login'),
              controller: _login,
              autocorrect: false,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(labelText: t.lobbyLogin),
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('staff-add'),
              onPressed: _login.text.trim().isEmpty
                  ? null
                  : () => unawaited(_add()),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(kNexTakTouch),
              ),
              child: Text(t.venueStaffAdd),
            ),
          ],
        ),
      ),
    );
  }
}
