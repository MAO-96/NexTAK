import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../l10n/app_localizations.dart';
import '../l10n/locale.dart';

/// 要在背景維持的連線。
class BackgroundLinks {
  const BackgroundLinks({
    this.tak = false,
    this.mesh = false,
    this.nav = false,
  });

  /// TAK Server 連線中（含重連中）。
  final bool tak;

  /// Meshtastic 電台連線中（含重連中）。
  final bool mesh;

  /// 導航中（鎖屏時繼續定位與語音提示）。
  final bool nav;

  bool get any => tak || mesh || nav;

  @override
  bool operator ==(Object other) =>
      other is BackgroundLinks &&
      other.tak == tak &&
      other.mesh == mesh &&
      other.nav == nav;

  @override
  int get hashCode => Object.hash(tak, mesh, nav);
}

/// 平台的背景常駐機制。Android 為前景服務（常駐通知）；其他平台見 PLATFORM-GAPS IOS-05、WIN-12。
abstract class LinkService {
  /// 啟動或更新常駐；回傳 false 表示系統不允許（例如缺少權限）。
  Future<bool> start(BackgroundLinks links, AppLocalizations t);

  Future<void> stop();
}

/// Android：`LinkService` 前景服務（android/app/src/main/kotlin/.../LinkService.kt）。
class AndroidLinkService implements LinkService {
  const AndroidLinkService();

  static const _channel = MethodChannel('app.nextak/link_service');

  @override
  Future<bool> start(BackgroundLinks links, AppLocalizations t) async {
    try {
      final ok = await _channel.invokeMethod<bool>('start', {
        'title': t.bgNotificationTitle,
        'text': links.tak && links.mesh
            ? t.bgNotificationBoth
            : links.tak
            ? t.bgNotificationTak
            : links.mesh
            ? t.bgNotificationMesh
            : t.bgNotificationNav,
        'channel': t.bgChannelName,
        // 位置回報走 location 類型；電台藍牙連線走 connectedDevice 類型。
        'location': true,
        'device': links.mesh,
      });
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on PlatformException {
      // 忽略
    } on MissingPluginException {
      // 忽略
    }
  }
}

/// 沒有背景常駐機制的平台：什麼都不做。
class NoLinkService implements LinkService {
  const NoLinkService();

  @override
  Future<bool> start(BackgroundLinks links, AppLocalizations t) async => false;

  @override
  Future<void> stop() async {}
}

/// 這個平台能否在背景維持連線（Android：前景服務；iOS、Windows 尚未支援）。
bool get backgroundSupported => !kIsWeb && Platform.isAndroid;

LinkService platformLinkService() =>
    backgroundSupported ? const AndroidLinkService() : const NoLinkService();

/// 依 TAK Server 與 Mesh 連線狀態啟停背景常駐：任一連線中就常駐，全部中斷就停止。
class BackgroundKeeper {
  BackgroundKeeper({
    required this.service,
    required this.source,
    required this.links,
    AppLocalizations Function()? strings,
  }) : _strings = strings ?? _systemStrings {
    source.addListener(_sync);
    _sync();
  }

  final LinkService service;
  final Listenable source;
  final BackgroundLinks Function() links;
  final AppLocalizations Function() _strings;

  BackgroundLinks _applied = const BackgroundLinks();
  bool _running = false;
  Future<void> _queue = Future.value();

  /// 目前是否已常駐。
  bool get running => _running;

  static AppLocalizations _systemStrings() => lookupAppLocalizations(
    resolveAppLocale(PlatformDispatcher.instance.locales),
  );

  void _sync() {
    final next = links();
    if (next == _applied) return;
    _applied = next;
    // 依序執行，避免快速連線／斷線時啟停順序錯亂。
    _queue = _queue.then((_) async {
      if (next.any) {
        _running = await service.start(next, _strings());
      } else if (_running) {
        _running = false;
        await service.stop();
      }
    });
  }

  /// 等待目前排隊的啟停完成（測試用）。
  Future<void> settle() => _queue;

  void dispose() {
    source.removeListener(_sync);
    if (_running) unawaited(service.stop());
    _running = false;
  }
}
