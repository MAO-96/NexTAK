import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/l10n/locale.dart';
import 'package:nextak/update/release_info.dart';
import 'package:nextak/update/update_controller.dart';
import 'package:nextak/update/update_page.dart';
import 'package:nextak/update/update_platform.dart';

class _FakePlatform implements UpdatePlatform {
  _FakePlatform({this.version = '0.2.0', this.result = InstallResult.started});

  String version;
  InstallResult result;
  final installs = <(String, String)>[];

  @override
  Future<InstalledApp?> installed() async => InstalledApp(
    versionName: version,
    versionCode: AppVersion.tryParse(version)!.versionCode,
    abis: const ['arm64-v8a', 'armeabi-v7a'],
  );

  @override
  Future<InstallResult> install(String path, String sha256) async {
    installs.add((path, sha256));
    return result;
  }
}

final _apkBytes = List<int>.generate(5000, (i) => i % 251);
final _apkSha = 'ab' * 32;

Map<String, dynamic> _release({
  String tag = 'v0.3.0',
  bool digest = true,
  bool sumFile = false,
  List<String> abis = const ['arm64-v8a'],
}) => {
  'tag_name': tag,
  'draft': false,
  'prerelease': false,
  'body': '- New feature',
  'published_at': '2026-12-16T00:00:00Z',
  'assets': [
    for (final abi in abis) ...[
      {
        'name': 'nextak-${tag.substring(1)}-$abi.apk',
        'browser_download_url':
            'https://github.com/$updateRepo/releases/download/$tag/nextak-${tag.substring(1)}-$abi.apk',
        'size': _apkBytes.length,
        if (digest) 'digest': 'sha256:${_apkSha.toUpperCase()}',
      },
      if (sumFile)
        {
          'name': 'nextak-${tag.substring(1)}-$abi.apk.sha256',
          'browser_download_url':
              'https://github.com/$updateRepo/releases/download/$tag/nextak-${tag.substring(1)}-$abi.apk.sha256',
          'size': 100,
        },
    ],
  ],
};

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('nextak-update-');
  });

  tearDown(() async {
    await tmp.delete(recursive: true);
  });

  UpdateController controller(UpdatePlatform? platform, MockClient client) =>
      UpdateController(
        platform: platform,
        settingsDir: Directory('${tmp.path}/settings'),
        cacheDir: Directory('${tmp.path}/cache'),
        client: client,
      );

  MockClient github({
    Map<String, dynamic>? release,
    int status = 200,
    String? sumBody,
    List<String>? log,
  }) => MockClient.streaming((req, _) async {
    log?.add('${req.method} ${req.url}');
    expect(req.headers['User-Agent'], contains('NexTAK'));
    if (req.url == latestReleaseUri) {
      return http.StreamedResponse(
        Stream.value(utf8.encode(jsonEncode(release ?? {}))),
        status,
      );
    }
    if (req.url.path.endsWith('.sha256')) {
      return http.StreamedResponse(Stream.value(utf8.encode(sumBody!)), 200);
    }
    if (req.url.path.endsWith('.apk')) {
      return http.StreamedResponse(
        Stream.fromIterable([
          _apkBytes.sublist(0, 2000),
          _apkBytes.sublist(2000),
        ]),
        200,
        contentLength: _apkBytes.length,
      );
    }
    return http.StreamedResponse(const Stream.empty(), 404);
  });

  test('版本號解析與比較', () {
    expect(AppVersion.tryParse('v1.2.3'), const AppVersion(1, 2, 3));
    expect(AppVersion.tryParse('0.2.0+2000'), const AppVersion(0, 2, 0));
    expect(AppVersion.tryParse('0.2.0-beta'), const AppVersion(0, 2, 0));
    expect(AppVersion.tryParse('1.2'), isNull);
    expect(AppVersion.tryParse('x.1.2'), isNull);
    expect(const AppVersion(0, 10, 0) > const AppVersion(0, 9, 99), isTrue);
    expect(const AppVersion(1, 2, 3).versionCode, 1002003);
  });

  test('依 ABI 挑 APK，沒有對應時用不分 ABI 的檔案', () {
    final r = ReleaseInfo.fromGitHub(_release(abis: ['armeabi-v7a']))!;
    expect(
      r.apkFor(['arm64-v8a', 'armeabi-v7a'])!.name,
      'nextak-0.3.0-armeabi-v7a.apk',
    );
    expect(r.apkFor(['x86_64']), isNull);
    final universal = ReleaseInfo.fromGitHub({
      ..._release(),
      'assets': [
        {
          'name': 'nextak-0.3.0.apk',
          'browser_download_url': 'https://example.com/nextak-0.3.0.apk',
          'size': 1,
        },
      ],
    })!;
    expect(universal.apkFor(['x86_64'])!.name, 'nextak-0.3.0.apk');
    expect(ReleaseInfo.fromGitHub({..._release(), 'prerelease': true}), isNull);
    expect(
      ReleaseInfo.fromGitHub({..._release(), 'tag_name': 'nightly'}),
      isNull,
    );
  });

  test('有新版：下載、帶 GitHub 摘要交給 Android 安裝', () async {
    final platform = _FakePlatform();
    final log = <String>[];
    final c = controller(platform, github(release: _release(), log: log));
    await c.init();
    expect(c.supported, isTrue);
    expect(await c.checkOnLaunch(), isTrue);
    expect(c.phase, UpdatePhase.available);
    expect(c.latest!.version, const AppVersion(0, 3, 0));

    await c.downloadAndInstall();
    expect(c.phase, UpdatePhase.installing);
    expect(platform.installs, hasLength(1));
    final (path, sha) = platform.installs.single;
    expect(path, endsWith('/cache/updates/nextak-0.3.0-arm64-v8a.apk'));
    expect(sha, _apkSha);
    expect(await File(path).readAsBytes(), _apkBytes);
    expect(log.where((l) => l.endsWith('.sha256')), isEmpty);
  });

  test('沒有 GitHub 摘要時讀 .sha256 校驗檔；兩者都沒有就不安裝', () async {
    final platform = _FakePlatform();
    final c = controller(
      platform,
      github(
        release: _release(digest: false, sumFile: true),
        sumBody: '$_apkSha  nextak-0.3.0-arm64-v8a.apk\n',
      ),
    );
    await c.init();
    await c.check();
    await c.downloadAndInstall();
    expect(platform.installs.single.$2, _apkSha);

    final none = _FakePlatform();
    final c2 = controller(none, github(release: _release(digest: false)));
    await c2.init();
    await c2.check();
    await c2.downloadAndInstall();
    expect(c2.phase, UpdatePhase.error);
    expect(c2.error, UpdateError.noChecksum);
    expect(none.installs, isEmpty);
  });

  test('已是最新版、沒有發佈、離線', () async {
    final c = controller(
      _FakePlatform(version: '0.3.0'),
      github(release: _release()),
    );
    await c.init();
    expect(await c.checkOnLaunch(), isFalse);
    expect(c.phase, UpdatePhase.upToDate);

    final none = controller(_FakePlatform(), github(status: 404));
    await none.init();
    await none.check();
    expect(none.error, UpdateError.noRelease);

    final offline = controller(
      _FakePlatform(),
      MockClient((_) => throw const SocketException('offline')),
    );
    await offline.init();
    expect(await offline.checkOnLaunch(), isFalse);
    expect(offline.error, UpdateError.network);
  });

  test('這台裝置沒有對應的 APK', () async {
    final c = controller(
      _FakePlatform(),
      github(release: _release(abis: ['x86_64'])),
    );
    await c.init();
    await c.check();
    expect(c.error, UpdateError.noCompatibleBuild);
    expect(c.latest!.version, const AppVersion(0, 3, 0));
  });

  test('安裝結果：需要允許安裝 App、簽章不符', () async {
    final platform = _FakePlatform(result: InstallResult.needsPermission);
    final c = controller(platform, github(release: _release()));
    await c.init();
    await c.check();
    await c.downloadAndInstall();
    expect(c.phase, UpdatePhase.downloaded);
    expect(c.needsPermission, isTrue);

    // 使用者允許後回來再按一次：不重新下載。
    platform.result = InstallResult.signatureMismatch;
    await c.install();
    expect(platform.installs, hasLength(2));
    expect(c.error, UpdateError.signatureMismatch);
  });

  test('關閉自動檢查後啟動不連網，設定會保存', () async {
    final log = <String>[];
    final c = controller(
      _FakePlatform(),
      github(release: _release(), log: log),
    );
    await c.init();
    await c.setAutoCheck(false);
    expect(await c.checkOnLaunch(), isFalse);
    expect(log, isEmpty);

    final again = controller(_FakePlatform(), github(release: _release()));
    await again.init();
    expect(again.autoCheck, isFalse);
  });

  test('不支援的平台不檢查', () async {
    final log = <String>[];
    final c = controller(null, github(release: _release(), log: log));
    await c.init();
    expect(c.supported, isFalse);
    expect(await c.checkOnLaunch(), isFalse);
    await c.check();
    expect(log, isEmpty);
  });

  testWidgets('啟動提示與關於頁', (tester) async {
    final platform = _FakePlatform();
    late UpdateController c;
    await tester.runAsync(() async {
      c = controller(platform, github(release: _release()));
      await c.init();
      await c.check();
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: supportedAppLocales[1],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: supportedAppLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showUpdatePrompt(context, c),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    await tester.pumpAndSettle();
    expect(find.textContaining('NexTAK 0.3.0 已發佈'), findsOneWidget);
    expect(find.text('- New feature'), findsOneWidget);
    await tester.tap(find.byKey(const Key('update-later')));
    await tester.pumpAndSettle();
    expect(platform.installs, isEmpty);

    await tester.pumpWidget(
      MaterialApp(
        locale: supportedAppLocales[1],
        localizationsDelegates: const [
          AppLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: supportedAppLocales,
        home: AboutUpdatePage(controller: c),
      ),
    );
    expect(find.text('版本 0.2.0'), findsOneWidget);
    expect(find.byKey(const Key('update-download')), findsOneWidget);
    await tester.runAsync(c.downloadAndInstall);
    await tester.pump();
    expect(find.textContaining('請依 Android 安裝畫面'), findsOneWidget);
    expect(platform.installs, hasLength(1));
  });
}
