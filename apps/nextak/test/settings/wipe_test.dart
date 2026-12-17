import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/settings/wipe.dart';
import 'package:nextak/settings/wipe_page.dart';
import 'package:nextak/tak/tak_settings.dart';

class _FakePlatform implements PlatformWipe {
  _FakePlatform(this.result);

  final bool result;
  int calls = 0;

  @override
  Future<bool> clearAll() async {
    calls++;
    return result;
  }
}

class _BrokenSecrets extends MemorySecretStore {
  @override
  Future<void> clear() async => throw StateError('keystore');
}

class _FakeWiper implements DataWiper {
  final List<bool> calls = [];

  @override
  Future<void> wipe({required bool includeMaps}) async =>
      calls.add(includeMaps);
}

void main() {
  late Directory root;
  late Directory support;
  late Directory cache;
  late MemorySecretStore secrets;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('wipe');
    support = await Directory('${root.path}/support').create();
    cache = await Directory('${root.path}/cache').create();
    for (final d in [
      ...AppDataDirs.personal,
      ...AppDataDirs.mapData,
      'future-feature',
    ]) {
      await File('${support.path}/$d/data.json').create(recursive: true);
    }
    await File('${support.path}/mbgl-offline.db').writeAsString('x');
    await File('${cache.path}/shared/a.zip').create(recursive: true);
    secrets = MemorySecretStore()..values['p12'] = 'secret';
  });

  tearDown(() => root.delete(recursive: true));

  List<String> names(Directory d) =>
      d.listSync().map((e) => e.path.split('/').last).toList()..sort();

  test('保留地圖：刪除身分、設定、作戰資料、未知資料夾、快取與密碼，地圖與離線資料庫留著', () async {
    var exited = 0;
    var disconnected = 0;
    final platform = _FakePlatform(true);
    final w = LocalDataWiper(
      supportDir: support,
      cacheDir: cache,
      secrets: secrets,
      platform: platform,
      beforeWipe: () async => disconnected++,
      exitApp: () => exited++,
    );
    await w.wipe(includeMaps: false);
    expect(names(support), ['maps', 'mbgl-offline.db', 'routing']);
    expect(names(cache), isEmpty);
    expect(secrets.values, isEmpty);
    expect(platform.calls, 0, reason: '保留地圖時不能用系統整機清除');
    expect(disconnected, 1);
    expect(exited, 1);
  });

  test('含地圖：平台整機清除成功時交給系統', () async {
    var exited = 0;
    final platform = _FakePlatform(true);
    await LocalDataWiper(
      supportDir: support,
      cacheDir: cache,
      secrets: secrets,
      platform: platform,
      exitApp: () => exited++,
    ).wipe(includeMaps: true);
    expect(platform.calls, 1);
    expect(exited, 0);
  });

  test('含地圖：平台不支援或失敗時逐一刪除全部', () async {
    var exited = 0;
    await LocalDataWiper(
      supportDir: support,
      cacheDir: cache,
      secrets: secrets,
      platform: _FakePlatform(false),
      beforeWipe: () async => throw StateError('offline'),
      exitApp: () => exited++,
    ).wipe(includeMaps: true);
    expect(names(support), isEmpty);
    expect(names(cache), isEmpty);
    expect(secrets.values, isEmpty);
    expect(exited, 1);
  });

  test('安全儲存出錯仍刪除檔案並結束 App；暫存資料夾也清掉', () async {
    var exited = 0;
    final tmp = await Directory('${root.path}/tmp').create();
    await File('${tmp.path}/package.zip').writeAsString('x');
    await LocalDataWiper(
      supportDir: support,
      cacheDir: cache,
      tempDir: tmp,
      secrets: _BrokenSecrets(),
      exitApp: () => exited++,
    ).wipe(includeMaps: false);
    expect(names(support), ['maps', 'mbgl-offline.db', 'routing']);
    expect(names(tmp), isEmpty);
    expect(exited, 1);
  });

  Future<void> pumpPage(WidgetTester tester, DataWiper wiper) =>
      tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: WipePage(wiper: wiper),
        ),
      );

  testWidgets('清除頁：確認兩次（第二次要長按）才清除，可選含地圖', (tester) async {
    final wiper = _FakeWiper();
    await pumpPage(tester, wiper);
    await tester.tap(find.byKey(const Key('wipe-include-maps')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('wipe-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('wipe-confirm-1')));
    await tester.pumpAndSettle();
    // 單擊不會清除。
    await tester.tap(find.byKey(const Key('wipe-confirm-2')));
    await tester.pumpAndSettle();
    expect(wiper.calls, isEmpty);
    await tester.longPress(find.byKey(const Key('wipe-confirm-2')));
    // 清除中顯示轉圈，不用 pumpAndSettle。
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(wiper.calls, [true]);
  });

  testWidgets('清除頁：第一次確認取消就不清除', (tester) async {
    final wiper = _FakeWiper();
    await pumpPage(tester, wiper);
    await tester.tap(find.byKey(const Key('wipe-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(wiper.calls, isEmpty);
    expect(find.byKey(const Key('wipe-confirm-2')), findsNothing);
  });
}
