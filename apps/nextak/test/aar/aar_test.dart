import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/aar/aar_recorder.dart';

void main() {
  late Directory dir;
  late DateTime now;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('nextak-aar');
    now = DateTime.utc(2026, 12, 17, 10);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  AarRecorder make() => AarRecorder(rootDir: dir, clock: () => now);
  int ms(DateTime t) => t.millisecondsSinceEpoch;

  test('記錄位置、聊天、警報後讀回重播', () async {
    final r = make();
    await r.init();
    expect(r.recordings, isEmpty);
    r.position('B', 'BRAVO', 25, 121); // 沒在記錄：忽略
    await r.start('Op');
    expect(r.recording, isTrue);
    final t0 = ms(now);
    r.position(AarRecorder.selfUid, 'ALPHA', 25, 121);
    // 記錄開始前很久的隊友位置不記。
    r.position('C', 'CHARLIE', 24, 120, atMs: t0 - 3 * 3600000);
    r.position('B', 'BRAVO', 25.001, 121, atMs: t0);
    // 5 秒內的位置不記。
    r.position('B', 'BRAVO', 25.002, 121, atMs: t0 + 2000);
    r.position('B', 'BRAVO', 25.003, 121, atMs: t0 + 60000);
    r.chat('m1', 'B', 'BRAVO', 'moving', t0 + 30000);
    r.chat('m1', 'B', 'BRAVO', 'moving', t0 + 30000);
    // 記錄開始很久以前的歷史訊息不記。
    r.chat('m0', 'B', 'BRAVO', 'old', t0 - 3600000);
    now = now.add(const Duration(seconds: 90));
    r.emergency('B', 'BRAVO', 'alert911', lat: 25.003, lon: 121);
    now = now.add(const Duration(seconds: 30));
    r.emergency('B', 'BRAVO', 'alert911', cancelled: true);
    await r.stop();
    expect(r.recording, isFalse);
    expect(r.recordings.single.name, 'Op');

    final rec = (await AarRecording.load(r.recordings.single.file))!;
    expect(rec.name, 'Op');
    expect(rec.callsigns['B'], 'BRAVO');
    expect(rec.callsigns.containsKey('C'), isFalse);
    expect(rec.positionsAt(t0 + 1000)['B']!.lat, 25.001);
    expect(rec.positionsAt(t0 + 61000)['B']!.lat, 25.003);
    expect(rec.trailsAt(t0 + 61000, const Duration(minutes: 10))['B'], [
      (25.001, 121.0),
      (25.003, 121.0),
    ]);
    expect(rec.timelineUntil(t0 + 31000).single.text, 'moving');
    expect(rec.activeAlertsAt(t0 + 95000).keys, ['B']);
    expect(rec.activeAlertsAt(rec.endMs), isEmpty);

    await r.delete(r.recordings.single);
    expect(r.recordings, isEmpty);
  });

  test('寫到一半的最後一行略過', () async {
    final f = File('${dir.path}/aar-1.jsonl')
      ..writeAsStringSync(
        '{"k":"h","v":1,"name":"X","start":1000}\n'
        '{"k":"p","t":2000,"u":"B","n":"BRAVO","a":25,"o":121}\n'
        '{"k":"c","t":3000,"u":"B","n":"BRAVO","x":"\u79fb',
      );
    // 最後一個中文字只寫了一半。
    final bytes = f.readAsBytesSync();
    f.writeAsBytesSync([...bytes, 0xE5, 0x8B]);
    final rec = (await AarRecording.load(f))!;
    expect(rec.events, hasLength(1));
    expect(rec.endMs, 2000);
    expect(await AarRecording.load(File('${dir.path}/none.jsonl')), isNull);
  });
}
