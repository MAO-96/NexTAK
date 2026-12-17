import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/ui/unit_age.dart';
import 'package:nextak/ui/display_settings.dart';

void main() {
  const min = 60000;

  test('剛更新為正常，超過 2 分鐘淡化，超過 stale 為過期', () {
    expect(
      unitFreshness(nowMs: 10 * min, receivedMs: 9 * min, staleMs: 20 * min),
      UnitFreshness.fresh,
    );
    expect(
      unitFreshness(nowMs: 10 * min, receivedMs: 7 * min, staleMs: 20 * min),
      UnitFreshness.aging,
    );
    expect(
      unitFreshness(nowMs: 21 * min, receivedMs: 20 * min, staleMs: 20 * min),
      UnitFreshness.stale,
    );
    expect(
      unitOpacity(UnitFreshness.stale),
      lessThan(unitOpacity(UnitFreshness.aging)),
    );
    // 對方時鐘慢 3 分鐘：stale 換成本機時鐘後仍是收到後 2 分鐘。
    expect(
      localStaleMs(
        receivedMs: 10 * min,
        timestampMs: 7 * min,
        staleMs: 9 * min,
      ),
      12 * min,
    );
    expect(
      localStaleMs(receivedMs: 10 * min, timestampMs: 0, staleMs: 9 * min),
      9 * min,
    );
    // Mesh 回報間隔 5 分鐘：3 分鐘沒更新還不淡化。
    expect(
      unitFreshness(
        nowMs: 10 * min,
        receivedMs: 7 * min,
        staleMs: 20 * min,
        agingAfter: const Duration(minutes: 10),
      ),
      UnitFreshness.fresh,
    );
    expect(minutesSince(nowMs: 10 * min, receivedMs: 7 * min - 1), 3);
    expect(minutesSince(nowMs: 0, receivedMs: min), 0);
  });

  test('保留時間存檔，重開後讀回；不在選項內的值不接受', () async {
    final dir = await Directory.systemTemp.createTemp('units');
    addTearDown(() => dir.delete(recursive: true));
    final s = DisplaySettings(rootDir: dir);
    await s.init();
    expect(s.keepStale, DisplaySettings.defaultKeepStale);
    await s.setKeepStale(const Duration(hours: 1));
    await s.setKeepStale(const Duration(minutes: 7));
    final again = DisplaySettings(rootDir: dir);
    await again.init();
    expect(again.keepStale, const Duration(hours: 1));
  });
}
