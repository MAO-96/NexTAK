import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nextak/background/link_service.dart';
import 'package:nextak/l10n/app_localizations.dart';
import 'package:nextak/l10n/locale.dart';

class _FakeService implements LinkService {
  final calls = <String>[];
  bool allow = true;

  @override
  Future<bool> start(BackgroundLinks links, AppLocalizations t) async {
    calls.add('start tak=${links.tak} mesh=${links.mesh}');
    return allow;
  }

  @override
  Future<void> stop() async => calls.add('stop');
}

class _Links extends ChangeNotifier {
  BackgroundLinks value = const BackgroundLinks();

  void set(BackgroundLinks v) {
    value = v;
    notifyListeners();
  }
}

void main() {
  AppLocalizations strings() => lookupAppLocalizations(supportedAppLocales[1]);

  test('任一連線開始就常駐，全部中斷才停止；狀態沒變不重複呼叫', () async {
    final service = _FakeService();
    final links = _Links();
    final keeper = BackgroundKeeper(
      service: service,
      source: links,
      links: () => links.value,
      strings: strings,
    );
    await keeper.settle();
    expect(service.calls, isEmpty);

    links.set(const BackgroundLinks(tak: true));
    links.set(const BackgroundLinks(tak: true));
    await keeper.settle();
    expect(keeper.running, isTrue);

    links.set(const BackgroundLinks(tak: true, mesh: true));
    links.set(const BackgroundLinks(mesh: true));
    links.set(const BackgroundLinks());
    await keeper.settle();
    expect(service.calls, [
      'start tak=true mesh=false',
      'start tak=true mesh=true',
      'start tak=false mesh=true',
      'stop',
    ]);
    expect(keeper.running, isFalse);
    keeper.dispose();
  });

  test('系統拒絕常駐時，斷線不呼叫 stop', () async {
    final service = _FakeService()..allow = false;
    final links = _Links();
    final keeper = BackgroundKeeper(
      service: service,
      source: links,
      links: () => links.value,
      strings: strings,
    );
    links.set(const BackgroundLinks(tak: true));
    await keeper.settle();
    expect(keeper.running, isFalse);
    links.set(const BackgroundLinks());
    await keeper.settle();
    expect(service.calls, ['start tak=true mesh=false']);
    keeper.dispose();
  });

  test('非 Android 平台不常駐', () async {
    expect(
      await const NoLinkService().start(
        const BackgroundLinks(tak: true),
        strings(),
      ),
      isFalse,
    );
  });
}
