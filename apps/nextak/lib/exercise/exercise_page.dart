import 'dart:async';

import 'package:flutter_zxing/scanner.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import 'exercise_controller.dart';

/// 時間長度（整分用分鐘，否則用秒）。
String exerciseDuration(AppLocalizations t, Duration d) =>
    d.inSeconds >= 60 && d.inSeconds % 60 == 0
    ? t.durationMinutes(d.inMinutes)
    : t.durationSeconds(d.inSeconds);

/// 倒數顯示 mm:ss。
String countdown(Duration d) {
  final s = d.isNegative ? 0 : d.inSeconds;
  return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
}

String casualtyLabel(AppLocalizations t, CasualtyStateDto s) => switch (s) {
  CasualtyStateDto.alive => t.casualtyAlive,
  CasualtyStateDto.downed => t.casualtyDowned,
  CasualtyStateDto.reviving => t.casualtyReviving,
  CasualtyStateDto.kia => t.casualtyKia,
};

/// 掃描 QR code（相機）。測試時可換掉。
typedef QrScanner = Future<String?> Function(BuildContext context);

Future<String?> cameraQrScanner(BuildContext context) async =>
    (await scanBarcode(context, formats: {BarcodeFormat.qrCode}))?.text;

/// 顯示 QR code。測試時可換掉（原生元件在主機測試無法繪製）。
typedef QrView = Widget Function(String data);

Widget barcodeQrView(String data) => Container(
  color: Colors.white,
  padding: const EdgeInsets.all(8),
  child: BarcodeView(data, width: 240, height: 240),
);

/// 演練頁：建立或加入演練、自己倒地、掃描救援、裁判判定、紀錄。
class ExercisePage extends StatelessWidget {
  const ExercisePage({
    super.key,
    required this.controller,
    required this.names,
    this.scanner = cameraQrScanner,
    this.qrView = barcodeQrView,
  });

  final ExerciseController controller;

  /// 已知隊友（uid → 呼號），裁判可直接判定。
  final Map<String, String> Function() names;
  final QrScanner scanner;
  final QrView qrView;

  static const reviveChoices = [
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 2),
    Duration(minutes: 5),
  ];
  static const bleedOutChoices = [
    Duration.zero,
    Duration(minutes: 2),
    Duration(minutes: 5),
    Duration(minutes: 10),
    Duration(minutes: 15),
    Duration(minutes: 30),
  ];

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.exercise)),
      body: ListenableBuilder(
        listenable: controller,
        builder: (context, _) =>
            controller.joined ? _joined(context, t) : _notJoined(context, t),
      ),
    );
  }

  Widget _notJoined(BuildContext context, AppLocalizations t) => ListView(
    padding: const EdgeInsets.all(12),
    children: [
      ListTile(
        key: const Key('exercise-create'),
        leading: const Icon(Icons.sports),
        title: Text(t.exerciseCreate),
        subtitle: Text(t.exerciseCreateHint),
        onTap: () => _create(context),
      ),
      ListTile(
        key: const Key('exercise-join'),
        leading: const Icon(Icons.qr_code_scanner),
        title: Text(t.exerciseJoin),
        onTap: () => _join(context),
      ),
    ],
  );

  Widget _joined(BuildContext context, AppLocalizations t) {
    final c = controller, cfg = c.config!;
    final known = names();
    String name(String uid) => uid == c.uid ? t.exerciseMe : known[uid] ?? uid;
    final players = {...c.others.keys, if (c.isReferee) ...known.keys}
      ..remove(c.uid);
    final now = DateTime.now().toUtc();
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(cfg.name, style: theme.textTheme.titleMedium),
                Text(
                  t.exerciseSettingsSummary(
                    exerciseDuration(t, Duration(seconds: cfg.reviveSeconds)),
                    cfg.bleedOutSeconds == 0
                        ? t.exerciseBleedOutOff
                        : exerciseDuration(
                            t,
                            Duration(seconds: cfg.bleedOutSeconds),
                          ),
                  ),
                ),
                Text(
                  t.exerciseMyState(casualtyLabel(t, c.state)),
                  key: const Key('exercise-my-state'),
                ),
                if (c.isReferee) ...[
                  const SizedBox(height: 8),
                  Text(
                    t.exerciseYouAreReferee,
                    style: TextStyle(color: theme.colorScheme.primary),
                  ),
                  const SizedBox(height: 8),
                  Center(child: qrView(cfg.toUri())),
                  Text(t.exerciseJoinQrHint, style: theme.textTheme.bodySmall),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('exercise-scan-revive'),
                      onPressed: c.state == CasualtyStateDto.alive
                          ? () => _scanRevive(context)
                          : null,
                      icon: const Icon(Icons.healing),
                      label: Text(t.exerciseScanRevive),
                    ),
                    OutlinedButton.icon(
                      key: const Key('exercise-mark-downed'),
                      onPressed: c.state == CasualtyStateDto.alive
                          ? () => _markDowned(context)
                          : null,
                      icon: const Icon(Icons.personal_injury),
                      label: Text(t.exerciseMarkDowned),
                    ),
                  ],
                ),
                for (final r in c.rescuing.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      t.exerciseRescuing(
                        name(r.key),
                        countdown(r.value.difference(now)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        _mission(context, t, name),
        if (players.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(t.exercisePlayers, style: theme.textTheme.titleSmall),
          ),
          for (final uid in players)
            ListTile(
              key: Key('exercise-player-$uid'),
              dense: true,
              title: Text(name(uid)),
              subtitle: Text(
                casualtyLabel(t, c.others[uid] ?? CasualtyStateDto.alive),
              ),
              trailing: c.isReferee
                  ? PopupMenuButton<ExerciseActionDto>(
                      key: Key('exercise-ref-$uid'),
                      onSelected: (a) => unawaited(c.referee(uid, a)),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: ExerciseActionDto.down,
                          child: Text(t.exerciseRefDown),
                        ),
                        PopupMenuItem(
                          value: ExerciseActionDto.kia,
                          child: Text(t.exerciseRefKia),
                        ),
                        PopupMenuItem(
                          value: ExerciseActionDto.restore,
                          child: Text(t.exerciseRefRestore),
                        ),
                      ],
                    )
                  : null,
            ),
        ],
        if (c.log.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Text(t.exerciseLog, style: theme.textTheme.titleSmall),
          ),
          for (final e in c.log.take(50))
            Text(
              '${_clock(e.at)}  ${name(e.actorUid)} → ${name(e.targetUid)}: '
              '${_what(t, e)}',
              style: theme.textTheme.bodySmall,
            ),
        ],
        const SizedBox(height: 16),
        TextButton(
          key: const Key('exercise-leave'),
          onPressed: () => _leave(context),
          child: Text(t.exerciseLeave),
        ),
      ],
    );
  }

  static String _clock(DateTime t) {
    final l = t.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(l.hour)}:${two(l.minute)}:${two(l.second)}';
  }

  String _objectiveName(String id) =>
      controller.claims.where((c) => c.objectiveId == id).firstOrNull?.name ??
      controller.objectives.where((o) => o.id == id).firstOrNull?.name ??
      id;

  String _what(AppLocalizations t, ExerciseLogEntry e) => switch (e.action) {
    ExerciseActionDto.claim => t.missionLogApply(_objectiveName(e.targetUid)),
    ExerciseActionDto.award => t.missionLogClaim(_objectiveName(e.targetUid)),
    ExerciseActionDto.objective => t.missionLogClaim(
      _objectiveName(e.targetUid),
    ),
    ExerciseActionDto.mission => t.missionLogUpdate,
    ExerciseActionDto.revive => t.exerciseLogRevive,
    ExerciseActionDto.down => t.exerciseRefDown,
    ExerciseActionDto.kia => t.exerciseRefKia,
    ExerciseActionDto.restore => t.exerciseRefRestore,
    ExerciseActionDto.status => casualtyLabel(
      t,
      e.state ?? CasualtyStateDto.alive,
    ),
  };

  Future<void> _create(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final name = TextEditingController();
    var revive = const Duration(seconds: 30);
    var bleed = Duration.zero;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(t.exerciseCreate),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  key: const Key('exercise-name'),
                  controller: name,
                  decoration: InputDecoration(labelText: t.exerciseName),
                ),
                const SizedBox(height: 12),
                DropdownMenu<Duration>(
                  key: const Key('exercise-revive'),
                  label: Text(t.exerciseReviveTime),
                  initialSelection: revive,
                  dropdownMenuEntries: [
                    for (final d in reviveChoices)
                      DropdownMenuEntry(
                        value: d,
                        label: exerciseDuration(t, d),
                      ),
                  ],
                  onSelected: (d) => setState(() => revive = d ?? revive),
                ),
                const SizedBox(height: 12),
                DropdownMenu<Duration>(
                  key: const Key('exercise-bleed'),
                  label: Text(t.exerciseBleedOut),
                  initialSelection: bleed,
                  dropdownMenuEntries: [
                    for (final d in bleedOutChoices)
                      DropdownMenuEntry(
                        value: d,
                        label: d == Duration.zero
                            ? t.exerciseBleedOutOff
                            : exerciseDuration(t, d),
                      ),
                  ],
                  onSelected: (d) => setState(() => bleed = d ?? bleed),
                ),
                const SizedBox(height: 8),
                Text(
                  t.exerciseCreateHint,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
            ),
            FilledButton(
              key: const Key('exercise-create-ok'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
            ),
          ],
        ),
      ),
    );
    final text = name.text.trim();
    if (ok != true) return;
    await controller.create(
      name: text.isEmpty ? t.exercise : text,
      revive: revive,
      bleedOut: bleed,
    );
  }

  void _snack(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _join(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final text = await scanner(context);
    if (text == null || !context.mounted) return;
    if (!await controller.join(text) && context.mounted) {
      _snack(context, t.exerciseJoinInvalid);
    }
  }

  static const missionChoices = [
    Duration(minutes: 10),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(minutes: 45),
    Duration(hours: 1),
    Duration(hours: 2),
    Duration(hours: 3),
  ];

  /// 任務模式（ADR-028）：狀態、掃描目標、得分；裁判另有開始／結束與目標清單。
  Widget _mission(
    BuildContext context,
    AppLocalizations t,
    String Function(String uid) name,
  ) {
    final c = controller;
    final theme = Theme.of(context);
    final scores = c.scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Card(
      key: const Key('mission-card'),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(t.missionTitle, style: theme.textTheme.titleMedium),
            StreamBuilder<void>(
              stream: Stream.periodic(const Duration(seconds: 1)),
              builder: (context, _) {
                final start = c.missionStart, end = c.missionEnd;
                final now = DateTime.now().toUtc();
                final text = start == null || end == null
                    ? t.missionFree
                    : now.isBefore(start)
                    ? t.missionNotStarted
                    : now.isBefore(end)
                    ? t.missionRunning(countdown(end.difference(now)))
                    : t.missionEnded;
                return Text(text, key: const Key('mission-status'));
              },
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  key: const Key('mission-scan'),
                  onPressed: c.state == CasualtyStateDto.alive
                      ? () => _scanObjective(context)
                      : null,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: Text(t.missionScan),
                ),
                if (c.isReferee && !c.missionRunning)
                  OutlinedButton.icon(
                    key: const Key('mission-start'),
                    onPressed: () => _startMission(context),
                    icon: const Icon(Icons.play_arrow),
                    label: Text(t.missionStart),
                  ),
                if (c.isReferee && c.missionRunning)
                  OutlinedButton.icon(
                    key: const Key('mission-end'),
                    onPressed: () => unawaited(c.endMission()),
                    icon: const Icon(Icons.stop),
                    label: Text(t.missionEnd),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(t.missionScores, style: theme.textTheme.titleSmall),
            if (c.claims.isEmpty) Text(t.missionNoClaims),
            for (final s in scores)
              Text(
                '${name(s.key)}  ${s.value}',
                key: Key('mission-score-${s.key}'),
                style: theme.textTheme.bodyLarge,
              ),
            for (final cl in c.claims)
              Text(
                t.missionClaimLine(cl.name, name(cl.actorUid), cl.points),
                style: theme.textTheme.bodySmall,
              ),
            if (c.pendingClaims.isNotEmpty)
              Text(
                t.missionPending(c.pendingClaims.length),
                key: const Key('mission-pending'),
                style: theme.textTheme.bodySmall,
              ),
            if (c.isReferee) ...[
              const SizedBox(height: 8),
              Text(t.missionObjectives, style: theme.textTheme.titleSmall),
              for (final o in c.objectives)
                ListTile(
                  key: Key('mission-objective-${o.id}'),
                  dense: true,
                  leading: const Icon(Icons.qr_code_2),
                  title: Text(o.name),
                  subtitle: Text('${t.missionPoints} ${o.points}'),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ObjectiveQrPage(
                        objective: o,
                        exerciseId: c.config!.id,
                        qrView: qrView,
                      ),
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: t.missionRemove,
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => unawaited(c.removeObjective(o.id)),
                  ),
                ),
              TextButton.icon(
                key: const Key('mission-add'),
                onPressed: () => _addObjective(context),
                icon: const Icon(Icons.add),
                label: Text(t.missionAddObjective),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _scanObjective(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final text = await scanner(context);
    if (text == null || !context.mounted) return;
    final r = controller.claimObjective(text);
    final last = controller.claims.lastOrNull;
    _snack(context, switch (r) {
      ClaimScanResult.claimed => t.missionClaimed(
        last?.name ?? '',
        last?.points ?? 0,
      ),
      ClaimScanResult.sent => t.missionClaimSent,
      ClaimScanResult.notJoined => t.exerciseNotJoined,
      ClaimScanResult.invalid => t.exerciseScanInvalid,
      ClaimScanResult.otherExercise => t.exerciseScanOther,
      ClaimScanResult.forged => t.missionForged,
      ClaimScanResult.notAlive => t.exerciseScanNotAlive,
      ClaimScanResult.notStarted => t.missionNotStartedYet,
      ClaimScanResult.ended => t.missionAlreadyEnded,
      ClaimScanResult.alreadyTaken => t.missionAlreadyTaken,
    });
  }

  Future<void> _startMission(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final limit = await showDialog<Duration>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(t.missionLimit),
        children: [
          for (final d in missionChoices)
            SimpleDialogOption(
              key: Key('mission-limit-${d.inMinutes}'),
              onPressed: () => Navigator.pop(ctx, d),
              child: Text(exerciseDuration(t, d)),
            ),
        ],
      ),
    );
    if (limit != null) await controller.startMission(limit);
  }

  Future<void> _addObjective(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final name = TextEditingController();
    var points = 10;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(t.missionAddObjective),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('mission-objective-name'),
                controller: name,
                autofocus: true,
                decoration: InputDecoration(labelText: t.missionObjectiveName),
              ),
              DropdownButtonFormField<int>(
                key: const Key('mission-objective-points'),
                initialValue: points,
                decoration: InputDecoration(labelText: t.missionPoints),
                items: [
                  for (final p in const [1, 5, 10, 20, 50, 100])
                    DropdownMenuItem(value: p, child: Text('$p')),
                ],
                onChanged: (v) => setState(() => points = v ?? points),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
            ),
            FilledButton(
              key: const Key('mission-objective-ok'),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
            ),
          ],
        ),
      ),
    );
    if (ok == true) await controller.addObjective(name.text, points);
  }

  Future<void> _scanRevive(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final text = await scanner(context);
    if (text == null || !context.mounted) return;
    final r = controller.startRevive(text);
    _snack(context, switch (r) {
      ReviveScanResult.started => t.exerciseReviveStarted(
        exerciseDuration(
          t,
          Duration(seconds: controller.config!.reviveSeconds),
        ),
      ),
      ReviveScanResult.notJoined => t.exerciseNotJoined,
      ReviveScanResult.invalid => t.exerciseScanInvalid,
      ReviveScanResult.otherExercise => t.exerciseScanOther,
      ReviveScanResult.self => t.exerciseScanSelf,
      ReviveScanResult.notAlive => t.exerciseScanNotAlive,
    });
  }

  Future<bool> _confirm(BuildContext context, String text) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
          FilledButton(
            key: const Key('exercise-confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _markDowned(BuildContext context) async {
    final t = AppLocalizations.of(context);
    if (await _confirm(context, t.exerciseMarkDownedConfirm)) {
      await controller.markSelfDowned();
    }
  }

  Future<void> _leave(BuildContext context) async {
    final t = AppLocalizations.of(context);
    if (await _confirm(context, t.exerciseLeaveConfirm)) {
      await controller.leave();
    }
  }
}

/// 倒地、救援中、陣亡時蓋住地圖的畫面（不能關閉）。倒地時顯示給救援者掃描的 QR code。
class DownedOverlay extends StatefulWidget {
  const DownedOverlay({
    super.key,
    required this.controller,
    this.qrView = barcodeQrView,
  });

  final ExerciseController controller;
  final QrView qrView;

  @override
  State<DownedOverlay> createState() => _DownedOverlayState();
}

class _DownedOverlayState extends State<DownedOverlay> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // 倒數每秒更新。
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final c = widget.controller;
    final now = DateTime.now().toUtc();
    final qr = c.reviveQr;
    final cfg = c.config;
    final white = Theme.of(context).textTheme.bodyLarge
        ?.copyWith(color: Colors.white);
    return Material(
      key: const Key('exercise-overlay'),
      color:
          (c.state == CasualtyStateDto.kia ? Colors.black : Colors.red.shade900)
              .withValues(alpha: 0.92),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  switch (c.state) {
                    CasualtyStateDto.downed => t.exerciseDownedTitle,
                    CasualtyStateDto.reviving => t.casualtyReviving,
                    _ => t.casualtyKia,
                  },
                  style: Theme.of(context).textTheme.headlineMedium
                      ?.copyWith(color: Colors.white),
                ),
                const SizedBox(height: 16),
                if (qr != null && cfg != null) ...[
                  widget.qrView(qr),
                  const SizedBox(height: 12),
                  Text(
                    t.exerciseDownedHint(
                      exerciseDuration(t, Duration(seconds: cfg.reviveSeconds)),
                    ),
                    style: white,
                    textAlign: TextAlign.center,
                  ),
                  if (c.bleedDeadline case final d?)
                    Text(
                      t.exerciseBleedOutIn(countdown(d.difference(now))),
                      style: white,
                    ),
                ],
                if (c.state == CasualtyStateDto.reviving &&
                    c.reviveUntil != null)
                  Text(
                    t.exerciseRevivingIn(
                      countdown(c.reviveUntil!.difference(now)),
                    ),
                    style: white,
                  ),
                if (c.state == CasualtyStateDto.kia)
                  Text(t.exerciseKiaHint, style: white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 目標 QR code 全螢幕頁（截圖列印或直接拿手機給對方掃）。
class ObjectiveQrPage extends StatelessWidget {
  const ObjectiveQrPage({
    super.key,
    required this.objective,
    required this.exerciseId,
    this.qrView = barcodeQrView,
  });

  final MissionObjective objective;
  final String exerciseId;
  final QrView qrView;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(t.missionTitle)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text(
            objective.name,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineMedium,
          ),
          Text(
            '${t.missionPoints} ${objective.points}',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Center(
            key: const Key('mission-objective-qr'),
            child: qrView(objective.toQr(exerciseId)),
          ),
          const SizedBox(height: 16),
          Text(t.missionObjectiveQrHint, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
