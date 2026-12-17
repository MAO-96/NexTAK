import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/main.dart';
import 'package:nextak/markers/marker_controller.dart';
import 'package:nextak/markers/photo_source.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;

class FakePhotos implements PhotoSource {
  FakePhotos({this.at, this.camera = true});

  final (double, double)? at;
  final bool camera;
  final picks = <bool>[];

  @override
  bool get canTakePhoto => camera;

  @override
  Future<String?> pick({required bool camera}) async {
    picks.add(camera);
    return '/fake/photo.jpg';
  }

  @override
  Future<(double, double)?> location(String path) async => at;
}

void main() {
  const me = (uid: 'NEXTAK-0000000000000001', callsign: 'ALPHA');

  Future<MarkerController> open(WidgetTester tester, FakePhotos photos) async {
    final markers = MarkerController(identity: () async => me);
    await markers.init();
    await tester.pumpWidget(
      NexTakApp(
        core: FakeCore(),
        maps: fakeMaps(),
        markers: markers,
        photos: photos,
      ),
    );
    await tester.tap(find.byKey(const Key('open-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-photo-marker')));
    await tester.pumpAndSettle();
    return markers;
  }

  testWidgets('拍照標記：用照片的拍攝位置放標記並附照片', (tester) async {
    final photos = FakePhotos(at: (25.5, 121.25));
    final markers = await open(tester, photos);
    await tester.tap(find.byKey(const Key('photo-camera')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('marker-name')), 'Bridge');
    await tester.tap(find.byKey(const Key('marker-save')));
    await tester.pumpAndSettle();

    expect(photos.picks, [true]);
    final m = markers.markers.single;
    expect((m.name, m.lat, m.lon), ('Bridge', 25.5, 121.25));
    expect(markers.photoPath(m.uid), '/fake/photo.jpg');
    expect(find.text("Placed at the photo's location"), findsOneWidget);
  });

  testWidgets('不能拍照的裝置直接開相簿；沒有位置時不放標記', (tester) async {
    final photos = FakePhotos(camera: false);
    final markers = await open(tester, photos);
    // 沒有相機：不顯示選單，直接選相簿。
    expect(find.byKey(const Key('photo-camera')), findsNothing);
    expect(photos.picks, [false]);
    // 測試環境沒有地圖與定位，無從決定位置。
    expect(find.byKey(const Key('marker-name')), findsNothing);
    expect(markers.markers, isEmpty);
    expect(find.textContaining('No location fix yet'), findsOneWidget);
  });
}
