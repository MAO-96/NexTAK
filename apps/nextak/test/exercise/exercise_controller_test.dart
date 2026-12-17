import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/exercise/exercise_controller.dart';

/// 假簽章：簽章內容 = 私鑰名稱，公鑰 `PK` 對應私鑰 `SK`。
class FakeCrypto implements ExerciseCrypto {
  @override
  RefereeKeyDto keygen() =>
      const RefereeKeyDto(privateKey: 'SK', publicKey: 'PK');

  @override
  ExerciseEventDto sign(String privateKey, ExerciseEventDto e) =>
      ExerciseEventDto(
        exerciseId: e.exerciseId,
        action: e.action,
        targetUid: e.targetUid,
        actorUid: e.actorUid,
        state: e.state,
        token: e.token,
        atS: e.atS,
        signature: privateKey,
        name: e.name,
        points: e.points,
        deadlineS: e.deadlineS,
      );

  @override
  bool verify(String publicKey, ExerciseEventDto e) =>
      publicKey == 'PK' && e.signature == 'SK';

  @override
  String claimProof(String token, String actorUid, int atS) =>
      '$token-$actorUid-$atS';
}

class FakeExerciseLink extends ChangeNotifier implements ExerciseLink {
  bool up = true;
  final sent = <ExerciseEventDto>[];
  final incoming = StreamController<ExerciseEventDto>.broadcast();

  @override
  bool get active => up;
  @override
  Listenable get changes => this;
  @override
  Stream<ExerciseEventDto> get events => incoming.stream;
  @override
  void send(ExerciseEventDto event) => sent.add(event);

  void setUp(bool v) {
    up = v;
    notifyListeners();
  }
}

void main() {
  late DateTime now;
  late FakeExerciseLink link;
  late Directory dir;

  ExerciseController make(String uid) => ExerciseController(
    rootDir: Directory('${dir.path}/$uid'),
    identity: () async => uid,
    crypto: FakeCrypto(),
    links: [link],
    clock: () => now,
  );

  setUp(() {
    now = DateTime.utc(2026, 12, 17, 8);
    link = FakeExerciseLink();
    dir = Directory.systemTemp.createTempSync('nextak-exercise');
  });

  ExerciseEventDto statusOf(ExerciseController c) => link.sent.lastWhere(
    (e) => e.action == ExerciseActionDto.status && e.targetUid == c.uid,
  );

  test('設定 QR code 來回轉換；格式錯誤回傳 null', () {
    const c = ExerciseConfig(
      id: 'a1b2c3d4',
      name: '夜間演練 A',
      reviveSeconds: 60,
      bleedOutSeconds: 300,
      refereeKey: 'PK_-x',
    );
    final back = ExerciseConfig.parse(c.toUri())!;
    expect(back.toJson(), c.toJson());
    expect(ExerciseConfig.parse('https://example.com'), isNull);
    expect(ExerciseConfig.parse(c.toUri().replaceAll('r=60', 'r=0')), isNull);
  });

  test('自己倒地 → 隊友掃 QR → 救援時間到恢復；狀態重開 App 仍在', () async {
    final referee = make('REF');
    await referee.init();
    final cfg = await referee.create(
      name: 'A',
      revive: const Duration(seconds: 30),
      bleedOut: Duration.zero,
    );
    expect(referee.isReferee, isTrue);

    final me = make('ME');
    await me.init();
    expect(await me.join(cfg.toUri()), isTrue);
    expect(me.isReferee, isFalse);
    await me.markSelfDowned();
    expect(me.state, CasualtyStateDto.downed);
    expect(statusOf(me).state, CasualtyStateDto.downed);
    final qr = me.reviveQr!;
    expect(qr, startsWith('nextak-revive:${cfg.id}:ME:'));
    expect(statusOf(me).token, isNull, reason: '倒地代碼不廣播');

    // 重開 App：仍是倒地，代碼不變。
    final again = make('ME');
    await again.init();
    expect(again.state, CasualtyStateDto.downed);
    expect(again.reviveQr, qr);

    // 倒地者不能救自己。
    expect(me.startRevive(qr), ReviveScanResult.self);

    final buddy = ExerciseController(
      identity: () async => 'BUDDY',
      crypto: FakeCrypto(),
      links: [link],
      clock: () => now,
    );
    await buddy.init();
    expect(buddy.startRevive(qr), ReviveScanResult.notJoined);
    await buddy.join(cfg.toUri());
    expect(buddy.startRevive('garbage'), ReviveScanResult.invalid);
    expect(buddy.startRevive(qr), ReviveScanResult.started);
    final revive = link.sent.last;
    expect(revive.action, ExerciseActionDto.revive);

    // 舊代碼或錯的代碼不能救。
    await me.handle(
      ExerciseEventDto(
        exerciseId: cfg.id,
        action: ExerciseActionDto.revive,
        targetUid: 'ME',
        actorUid: 'BUDDY',
        token: 'wrong',
        atS: 0,
      ),
    );
    expect(me.state, CasualtyStateDto.downed);

    await me.handle(revive);
    expect(me.state, CasualtyStateDto.reviving);
    expect(me.rescuerUid, 'BUDDY');
    expect(me.reviveQr, isNull);

    now = now.add(const Duration(seconds: 29));
    await me.tick();
    expect(me.state, CasualtyStateDto.reviving);
    now = now.add(const Duration(seconds: 1));
    await me.tick();
    expect(me.state, CasualtyStateDto.alive);
    expect(statusOf(me).state, CasualtyStateDto.alive);

    // 同一個 QR 再掃一次也沒用（代碼已用掉）。
    await me.handle(revive);
    expect(me.state, CasualtyStateDto.alive);
  });

  test('陣亡時間到判定陣亡，只有裁判能恢復；偽造或重播的判定無效', () async {
    final referee = make('REF');
    await referee.init();
    final cfg = await referee.create(
      name: 'B',
      revive: const Duration(seconds: 30),
      bleedOut: const Duration(minutes: 5),
    );
    final me = make('ME');
    await me.init();
    await me.join(cfg.toUri());
    await me.markSelfDowned();
    now = now.add(const Duration(minutes: 5));
    await me.tick();
    expect(me.state, CasualtyStateDto.kia);
    expect(me.reviveQr, isNull);

    // 隊友沒有私鑰，偽造的恢復無效。
    final forged = ExerciseEventDto(
      exerciseId: cfg.id,
      action: ExerciseActionDto.restore,
      targetUid: 'ME',
      actorUid: 'CHEATER',
      atS: now.millisecondsSinceEpoch ~/ 1000,
      signature: 'nope',
    );
    await me.handle(forged);
    expect(me.state, CasualtyStateDto.kia);

    await referee.referee('ME', ExerciseActionDto.restore);
    final restore = link.sent.last;
    expect(restore.signature, 'SK');
    expect(referee.others['ME'], CasualtyStateDto.alive);
    await me.handle(restore);
    expect(me.state, CasualtyStateDto.alive);

    // 裁判標記倒地；之後重播舊的恢復不會生效。
    await referee.referee('ME', ExerciseActionDto.down);
    await me.handle(link.sent.last);
    expect(me.state, CasualtyStateDto.downed);
    await me.handle(restore);
    expect(me.state, CasualtyStateDto.downed);

    // 其他演練的事件不理會。
    await me.handle(
      ExerciseEventDto(
        exerciseId: 'other',
        action: ExerciseActionDto.restore,
        targetUid: 'ME',
        actorUid: 'REF',
        atS: 9999999999,
        signature: 'SK',
      ),
    );
    expect(me.state, CasualtyStateDto.downed);
  });

  test('隊友狀態、連上時重送、救援沒回應時重送', () async {
    final referee = make('REF');
    await referee.init();
    final cfg = await referee.create(
      name: 'C',
      revive: const Duration(seconds: 30),
      bleedOut: Duration.zero,
    );
    final me = make('ME');
    await me.init();
    await me.join(cfg.toUri());
    await me.handle(
      ExerciseEventDto(
        exerciseId: cfg.id,
        action: ExerciseActionDto.status,
        targetUid: 'BOB',
        actorUid: 'BOB',
        state: CasualtyStateDto.downed,
        atS: 0,
      ),
    );
    expect(me.others['BOB'], CasualtyStateDto.downed);

    link.setUp(false);
    link.sent.clear();
    link.setUp(true);
    expect(statusOf(me).state, CasualtyStateDto.alive, reason: '連上時重送');

    link.sent.clear();
    expect(
      me.startRevive('nextak-revive:${cfg.id}:BOB:abcd'),
      ReviveScanResult.started,
    );
    expect(me.rescuing.keys, ['BOB']);
    now = now.add(ExerciseController.reviveRetry);
    await me.tick();
    expect(
      link.sent.where((e) => e.action == ExerciseActionDto.revive).length,
      2,
    );
    // BOB 回報救援中 → 不再重送。
    await me.handle(
      ExerciseEventDto(
        exerciseId: cfg.id,
        action: ExerciseActionDto.status,
        targetUid: 'BOB',
        actorUid: 'BOB',
        state: CasualtyStateDto.reviving,
        atS: 1,
      ),
    );
    now = now.add(ExerciseController.reviveRetry);
    await me.tick();
    expect(
      link.sent.where((e) => e.action == ExerciseActionDto.revive).length,
      2,
    );
    expect(
      me.startRevive('nextak-revive:other:BOB:abcd'),
      ReviveScanResult.otherExercise,
    );

    await me.leave();
    expect(me.joined, isFalse);
    final again = make('ME');
    await again.init();
    expect(again.joined, isFalse);
  });

  test('任務模式：裁判建立目標、開始任務、隊員申請由裁判確認、得分同步、防冒用', () async {
    final referee = make('REF');
    await referee.init();
    final cfg = await referee.create(
      name: 'M',
      revive: const Duration(seconds: 30),
      bleedOut: Duration.zero,
    );
    final docs = (await referee.addObjective('機密資料 A', 20))!;
    final vip = (await referee.addObjective('抓到目標人物', 50))!;
    expect(referee.objectives, hasLength(2));
    final a = make('A');
    await a.init();
    await a.join(cfg.toUri());
    final b = make('B');
    await b.init();
    await b.join(cfg.toUri());
    expect(
      MissionObjective.decodeName(MissionObjective.encodeName('機密資料 A')),
      '機密資料 A',
    );
    // Mesh 上截短的名稱仍可顯示前段。
    expect(
      MissionObjective.decodeName(
        MissionObjective.encodeName('機密資料').substring(0, 8),
      ),
      '機密',
    );

    await referee.startMission(const Duration(minutes: 30));
    final mission = link.sent.lastWhere(
      (e) => e.action == ExerciseActionDto.mission,
    );
    await a.handle(mission);
    await b.handle(mission);
    expect(a.missionRunning, isTrue);
    now = now.add(const Duration(minutes: 1));

    // A 掃描 → 申請（只帶證明，不帶目標代碼）。
    expect(a.claimObjective(docs.toQr(cfg.id)), ClaimScanResult.sent);
    final claim = link.sent.last;
    expect(claim.action, ExerciseActionDto.claim);
    expect(claim.token, isNot(contains(docs.signature)));
    expect(a.pendingClaims, {docs.id});

    // B 冒用 A 的申請改成自己：證明不符，裁判不確認。
    await referee.handle(
      ExerciseEventDto(
        exerciseId: claim.exerciseId,
        action: claim.action,
        targetUid: claim.targetUid,
        actorUid: 'B',
        token: claim.token,
        atS: claim.atS - 10,
      ),
    );
    expect(referee.claims, isEmpty);

    // 裁判確認 A，送出歸屬；A、B 收到後得分一致。
    await referee.handle(claim);
    final award = link.sent.last;
    final named = link.sent[link.sent.length - 2];
    expect(award.action, ExerciseActionDto.award);
    expect(award.token, 'A');
    expect(award.name, isNull, reason: '名稱另外簽章公布');
    expect(named.action, ExerciseActionDto.objective);
    await a.handle(award);
    await b.handle(named);
    await b.handle(award);
    // 晚加入者先收到確認、後收到任務時間：得分不被清掉。
    final late = make('C');
    await late.init();
    await late.join(cfg.toUri());
    await late.handle(named);
    await late.handle(award);
    await late.handle(mission);
    expect(late.scores, {'A': 20});
    // 偽造名稱（簽章不符）不採用。
    await late.handle(
      ExerciseEventDto(
        exerciseId: cfg.id,
        action: ExerciseActionDto.objective,
        targetUid: docs.id,
        actorUid: 'B',
        atS: named.atS,
        name: MissionObjective.encodeName('假的'),
        points: 20,
        signature: 'XX',
      ),
    );
    expect(late.claims.single.name, '機密資料 A');
    expect(a.pendingClaims, isEmpty);
    expect(referee.scores, {'A': 20});
    expect(b.scores, {'A': 20});
    expect(b.claims.single.name, '機密資料 A');
    expect(b.claimObjective(docs.toQr(cfg.id)), ClaimScanResult.alreadyTaken);

    // 偽造（簽章不符）、其他演練、格式錯誤。
    expect(
      b.claimObjective(docs.toQr(cfg.id).replaceFirst(RegExp(r':SK$'), ':XX')),
      ClaimScanResult.forged,
    );
    expect(
      b.claimObjective('nextak-obj:zzzz:o1:YQ:1:t:SK'),
      ClaimScanResult.otherExercise,
    );
    expect(b.claimObjective('hello'), ClaimScanResult.invalid);

    // 倒地時掃描被拒；裁判也不確認已知倒地者的申請。
    await b.markSelfDowned();
    expect(b.claimObjective(vip.toQr(cfg.id)), ClaimScanResult.notAlive);
    await referee.handle(statusOf(b));
    final at = now.millisecondsSinceEpoch ~/ 1000;
    await referee.handle(
      ExerciseEventDto(
        exerciseId: cfg.id,
        action: ExerciseActionDto.claim,
        targetUid: vip.id,
        actorUid: 'B',
        token: '${vip.token}-B-$at',
        atS: at,
      ),
    );
    expect(referee.claims, hasLength(1));

    // 重開 App 保留目標與得分。
    final again = make('REF');
    await again.init();
    expect(again.objectives.map((o) => o.name), ['機密資料 A', '抓到目標人物']);
    expect(again.scores, {'A': 20});

    // 時間到後不能再取得；裁判按「結束」也不會延後原本的結束時間。
    now = now.add(const Duration(minutes: 30));
    expect(a.missionRunning, isFalse);
    expect(a.claimObjective(vip.toQr(cfg.id)), ClaimScanResult.ended);
    final end = referee.missionEnd;
    await referee.endMission();
    expect(referee.missionEnd, end);

    // 新任務重新計分；上一場的確認重送與申請都不套用。
    now = now.add(const Duration(minutes: 1));
    await referee.startMission(const Duration(minutes: 10));
    expect(referee.scores, isEmpty);
    await referee.handle(claim);
    expect(referee.scores, isEmpty, reason: '上一場的申請不受理');
    // 從清單移除的目標，印出的 QR code 仍可取得。
    await referee.removeObjective(vip.id);
    expect(referee.objectives.map((o) => o.id), [docs.id]);
    final at2 = now.millisecondsSinceEpoch ~/ 1000;
    await referee.handle(
      ExerciseEventDto(
        exerciseId: cfg.id,
        action: ExerciseActionDto.claim,
        targetUid: vip.id,
        actorUid: 'A',
        token: '${vip.token}-A-$at2',
        atS: at2,
      ),
    );
    expect(referee.scores, {'A': 50});
    await b.handle(
      link.sent.lastWhere((e) => e.action == ExerciseActionDto.mission),
    );
    await b.handle(award);
    expect(b.scores, isEmpty);
  });
}
