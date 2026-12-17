import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/mesh/mesh_bridge.dart';
import 'package:nextak/mesh/mesh_controller.dart';
import 'package:nextak/mesh/mesh_link.dart';
import 'package:nextak/mesh/mesh_page.dart';
import 'package:nextak/mesh/mesh_settings.dart';

import '../tak/fake_tak.dart' show FakeLocation;
import 'mesh_controller_test.dart' show FakeLink, FakeMeshBridge;

void main() {
  testWidgets('電台頁：選電台角色會寫入，選廣播間隔會保存', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final link = FakeLink();
    final bridge = FakeMeshBridge();
    final store = MeshSettingsStore(
      rootDir: Directory.systemTemp.createTempSync('nextak-mesh-page'),
    );
    // 控制器要在真實時間區建立，內部的 Future 鏈才會在 runAsync 中推進。
    late final MeshController c;
    MeshController build() => MeshController(
      bridge: bridge,
      link: link,
      location: FakeLocation(),
      settingsStore: store,
      identity: () async =>
          const MeshIdentity(uid: 'NEXTAK-0000000000000001', callsign: 'ALPHA'),
    );
    bridge.scripted[0x01] = const [
      MeshEventDto(
        kind: MeshEventKind.ready,
        isContact: false,
        nativeText: false,
      ),
    ];
    await tester.runAsync(() async {
      c = build();
      await c.init();
      link.reads.add(Uint8List.fromList([0x01]));
      await c.connect(const MeshRadioDevice(id: 'AA:BB', name: 'radio'));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    expect(c.active, isTrue);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MeshPage(controller: c),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('mesh-role')), findsOneWidget);

    await tester.tap(find.byKey(const Key('mesh-role')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('TAK (with ATAK teammates)').last);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(bridge.roles, ['TAK']);

    await tester.tap(find.byKey(const Key('mesh-interval')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 min').last);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    expect(c.reportInterval, const Duration(minutes: 5));

    await tester.runAsync(() => c.disconnect(remember: false));
  });
}
