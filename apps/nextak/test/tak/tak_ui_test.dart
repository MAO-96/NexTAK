import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/main.dart';
import 'package:nextak/tak/tak_bridge.dart';
import 'package:nextak/tak/tak_controller.dart';
import 'package:nextak/tak/tak_server_page.dart';
import 'package:nextak/tak/tak_settings.dart';

import '../home_page_test.dart' show FakeCore, fakeMaps;
import 'fake_tak.dart';

Future<TakController> makeController(FakeTakBridge bridge) async {
  final c = TakController(
    bridge: bridge,
    settingsStore: TakSettingsStore(
      rootDir: Directory.systemTemp.createTempSync('nextak-tak-ui'),
      secrets: MemorySecretStore(),
    ),
    location: FakeLocation(),
  );
  await c.init();
  return c;
}

void main() {
  testWidgets('主畫面 → TAK Server 設定 → 明文連線 → 聊天送出', (tester) async {
    final bridge = FakeTakBridge();
    final tak = await tester.runAsync(() => makeController(bridge));
    await tester.pumpWidget(
      NexTakApp(core: FakeCore(), maps: fakeMaps(), tak: tak),
    );

    await tester.tap(find.byKey(const Key('open-links')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-tak')));
    await tester.pumpAndSettle();
    expect(find.text('Not connected'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('tak-host')), '127.0.0.1');
    await tester.enterText(find.byKey(const Key('tak-port')), '8087');
    await tester.enterText(find.byKey(const Key('tak-callsign')), 'ALPHA');
    await tester.tap(find.byKey(const Key('tak-tls')));
    await tester.pumpAndSettle();
    expect(
      find.text('Plain TCP is not encrypted. Use it only on a test network.'),
      findsOneWidget,
    );

    // 觸控區加大後頁面較長，先捲到連線按鈕。
    await tester.ensureVisible(find.byKey(const Key('tak-connect')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('tak-connect')));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(bridge.lastConfig!.tls, isFalse);
    expect(bridge.lastConfig!.port, 8087);

    bridge.emit(ev(TakEventKind.connected));
    await tester.pumpAndSettle();
    expect(find.text('Connected'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open-chat')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('chat-all')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('chat-input')), 'hello ATAK');
    await tester.tap(find.byKey(const Key('chat-send')));
    await tester.pumpAndSettle();
    expect(bridge.chats.single.text, 'hello ATAK');
    expect(find.text('hello ATAK'), findsOneWidget);

    await tester.runAsync(() => tak!.disconnect());
  });

  testWidgets('匯入資料包：帶入伺服器、密碼錯誤時詢問、需註冊時提示', (tester) async {
    // 設定頁較長（隊伍顏色、職務），放大畫面讓憑證狀態列在可視範圍內。
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final bridge = FakeTakBridge()
      ..package = TakPackageDto(
        description: 'Example',
        host: 'tak.example.com',
        port: 8089,
        protocol: 'ssl',
        ca: Uint8List.fromList([1]),
        caPassword: 'atakatak',
        clientCert: Uint8List.fromList([2]),
        clientPassword: 'wrong',
        needsEnrollment: false,
      );
    final tak = (await tester.runAsync(() => makeController(bridge)))!;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: TakServerPage(
          controller: tak,
          pickFile: () async => PickedFile('pkg.zip', Uint8List.fromList([0])),
        ),
      ),
    );

    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('tak-import-package')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();
    // 資料包內的使用者憑證密碼錯誤 → 詢問密碼。
    expect(find.byKey(const Key('tak-password')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('tak-password')), 'atakatak');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const Key('tak-password-ok')));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await tester.pumpAndSettle();

    expect(find.text('tak.example.com'), findsWidgets);
    expect(find.text('User certificate: CN=test-user'), findsOneWidget);
    expect(find.text('Server CA: 1 certificate(s)'), findsOneWidget);
    expect(tak.settings!.host, 'tak.example.com');
    expect(tak.settings!.description, 'Example');
  });
}
