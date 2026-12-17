import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/map/measure.dart';

void main() {
  test('距離與方位', () {
    // 往正北 1 度約 111.2 公里。
    expect(distanceMeters(25, 121, 26, 121), closeTo(111195, 50));
    expect(bearingDegrees(25, 121, 26, 121), closeTo(0, 1e-6));
    expect(bearingDegrees(25, 121, 25, 122), closeTo(89.79, 0.05));
    expect(bearingDegrees(25, 121, 24, 121), closeTo(180, 1e-6));
    expect(bearingDegrees(25, 121, 25, 120), closeTo(270.21, 0.05));
    expect(formatDistance(850.4), '850 m');
    expect(formatDistance(1250), '1.25 km');
    expect(formatDistance(23456), '23.5 km');
    expect(formatBearing(45.4), '045°');
    expect(formatBearing(359.6), '000°');
    expect(walkingEta(5000), const Duration(hours: 1));
  });

  test('量測固定與移除、追蹤抵達只提醒一次', () {
    final m = MeasureController();
    var notified = 0;
    m.addListener(() => notified++);
    m.startMeasure(25, 121);
    m.pin((25.01, 121));
    expect(m.from, isNull);
    expect(m.pinned.single.distanceM, closeTo(1112, 2));
    m.removePinned(m.pinned.single.id);
    expect(m.pinned, isEmpty);

    expect(m.checkArrival(10), isFalse, reason: '沒有追蹤目標');
    m.startHound('ANDROID-1', 'Alpha');
    expect(m.checkArrival(500), isFalse);
    expect(m.checkArrival(40), isTrue);
    expect(m.checkArrival(30), isFalse);
    expect(m.checkArrival(80), isFalse, reason: '還沒離開 100 公尺');
    expect(m.checkArrival(40), isFalse);
    expect(m.checkArrival(150), isFalse);
    expect(m.checkArrival(45), isTrue, reason: '離開後再接近重新提醒');
    m.stopHound();
    expect(m.houndUid, isNull);
    expect(notified, 5);
  });
}
